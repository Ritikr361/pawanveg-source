<?php

namespace App\Console\Commands;

use Illuminate\Console\Command;
use App\Helpers\FirestoreHelper;
use Razorpay\Api\Api;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;

class PaymentReconciliationCommand extends Command
{
    protected $signature = 'payment:reconcile';
    protected $description = 'Reconciles active payment sessions against Razorpay APIs';

    protected function getRazorpayClient()
    {
        $key = env('RAZORPAY_KEY');
        $secret = env('RAZORPAY_SECRET');

        if (!$key || !$secret) {
            $settings = FirestoreHelper::getDocument('settings/razorpaySettings');
            if ($settings) {
                $key = $settings['razorpayKey'] ?? '';
                $secret = $settings['razorpaySecret'] ?? '';
            }
        }

        if (!$key || !$secret) {
            throw new \Exception("Razorpay credentials not configured.");
        }

        return new Api($key, $secret);
    }

    public function handle()
    {
        $this->info('Starting payment reconciliation...');
        Log::info('Reconciliation cron job started.');

        try {
            $client = $this->getRazorpayClient();
        } catch (\Exception $e) {
            $this->error($e->getMessage());
            return 1;
        }

        // Query Firestore for orders in OUT_FOR_DELIVERY or similar active states, or with payment_status = QR_GENERATED / WAITING_PAYMENT
        // Note: Firestore Helper queryCollection takes single filters, we will get all QR_GENERATED orders.
        $orders = FirestoreHelper::queryCollection('restaurant_orders', 'payment_status', '==', 'QR_GENERATED');

        if (empty($orders)) {
            $this->info('No orders in QR_GENERATED status found.');
            return 0;
        }

        foreach ($orders as $order) {
            $orderId = $order['id'] ?? null;
            if (!$orderId) continue;

            $qrId = $order['razorpay_qr_id'] ?? ($order['active_payment_session']['qr_id'] ?? null);
            if (!$qrId) continue;

            $lockedAmount = (float)($order['locked_payment_amount'] ?? 0);
            $expiryAt = (int)($order['qr_expiry_at'] ?? 0);

            try {
                // Fetch QR code status from Razorpay
                $qrCode = $client->qrCode->fetch($qrId);
                $payments = $qrCode->payments(); // Fetch payments received on this QR

                $hasSuccessfulPayment = false;
                $successfulPaymentEntity = null;

                foreach ($payments['items'] ?? [] as $payment) {
                    if ($payment['status'] === 'captured') {
                        $paymentAmount = $payment['amount'] / 100;
                        // Verify amount matches
                        if (abs($paymentAmount - $lockedAmount) <= 0.05) {
                            $hasSuccessfulPayment = true;
                            $successfulPaymentEntity = $payment;
                            break;
                        }
                    }
                }

                if ($hasSuccessfulPayment && $successfulPaymentEntity) {
                    // Update Firestore status to PAYMENT_RECEIVED
                    $updateData = [
                        'payment_status' => 'PAYMENT_RECEIVED',
                        'payment_method' => 'razorpay',
                        'razorpay_payment_id' => $successfulPaymentEntity['id'],
                        'payment_received_at' => time(),
                        'active_payment_session.status' => 'PAYMENT_RECEIVED'
                    ];

                    FirestoreHelper::setDocument("restaurant_orders/{$orderId}", $updateData);

                    // Insert audit log
                    DB::table('order_payment_history')->insert([
                        'order_id' => $orderId,
                        'action_type' => 'RECONCILIATION_SUCCESS',
                        'old_status' => 'QR_GENERATED',
                        'new_status' => 'PAYMENT_RECEIVED',
                        'actor_type' => 'system',
                        'actor_id' => 'reconciliation_cron',
                        'metadata' => json_encode([
                            'payment_id' => $successfulPaymentEntity['id'],
                            'amount' => $successfulPaymentEntity['amount'] / 100
                        ]),
                        'created_at' => now(),
                        'updated_at' => now()
                    ]);

                    $this->info("Order {$orderId} successfully reconciled and marked as paid.");
                    Log::info("Order {$orderId} reconciled as PAID via cron.");

                } elseif (time() > $expiryAt) {
                    // QR has expired and no payment was made, close session
                    $updateData = [
                        'payment_status' => 'QR_EXPIRED',
                        'active_payment_session.status' => 'QR_EXPIRED'
                    ];
                    FirestoreHelper::setDocument("restaurant_orders/{$orderId}", $updateData);

                    DB::table('order_payment_history')->insert([
                        'order_id' => $orderId,
                        'action_type' => 'QR_EXPIRED',
                        'old_status' => 'QR_GENERATED',
                        'new_status' => 'QR_EXPIRED',
                        'actor_type' => 'system',
                        'actor_id' => 'reconciliation_cron',
                        'metadata' => json_encode(['reason' => 'expiry_time_passed']),
                        'created_at' => now(),
                        'updated_at' => now()
                    ]);

                    $this->info("Order {$orderId} QR expired.");
                }

            } catch (\Exception $e) {
                Log::error("Failed to reconcile order {$orderId}: " . $e->getMessage());
                $this->error("Failed for {$orderId}: " . $e->getMessage());
            }
        }

        $this->info('Reconciliation completed.');
        return 0;
    }
}
