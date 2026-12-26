<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use App\Helpers\FirestoreHelper;
use Razorpay\Api\Api;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;

class RazorpayQrController extends Controller
{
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

    protected function getWebhookSecret()
    {
        $secret = env('RAZORPAY_WEBHOOK_SECRET');
        if (!$secret) {
            $settings = FirestoreHelper::getDocument('settings/razorpaySettings');
            $secret = $settings['razorpayWebhookSecret'] ?? ''; // custom setting or default
        }
        return $secret;
    }

    private function logHistory($orderId, $action, $oldStatus, $newStatus, $actorType, $actorId, $metadata = [])
    {
        try {
            DB::table('order_payment_history')->insert([
                'order_id' => $orderId,
                'action_type' => $action,
                'old_status' => $oldStatus,
                'new_status' => $newStatus,
                'actor_type' => $actorType,
                'actor_id' => $actorId,
                'metadata' => json_encode($metadata),
                'created_at' => now(),
                'updated_at' => now(),
            ]);
            Log::info("Audit log written: {$action} for Order {$orderId}");
        } catch (\Exception $e) {
            Log::error("Failed to write audit history log: " . $e->getMessage());
        }
    }

    public function generateQrCode(Request $request)
    {
        $request->validate([
            'order_id' => 'required|string',
            'driver_id' => 'required|string',
        ]);

        $orderId = $request->order_id;
        $driverId = $request->driver_id;

        try {
            $order = FirestoreHelper::getDocument("restaurant_orders/{$orderId}");
            if (!$order) {
                return response()->json([
                    'success' => false,
                    'error_code' => 'ORDER_NOT_FOUND',
                    'message' => 'Order not found.'
                ], 404);
            }

            // Verify order belongs to driver
            $assignedDriverId = $order['driverID'] ?? ($order['driverId'] ?? null);
            if ($assignedDriverId !== $driverId) {
                return response()->json([
                    'success' => false,
                    'error_code' => 'UNAUTHORIZED_DRIVER',
                    'message' => 'Order is not assigned to this driver.'
                ], 403);
            }

            // Validate status rules
            $paymentStatus = $order['payment_status'] ?? 'PENDING';
            if ($paymentStatus === 'PAYMENT_RECEIVED') {
                return response()->json([
                    'success' => false,
                    'error_code' => 'ALREADY_PAID',
                    'message' => 'This order has already been paid.'
                ], 400);
            }

            $orderStatus = $order['status'] ?? '';
            // Allow OUT_FOR_DELIVERY or similar active delivery states
            if ($orderStatus === 'DELIVERED') {
                return response()->json([
                    'success' => false,
                    'error_code' => 'ORDER_DELIVERED',
                    'message' => 'Order has already been completed.'
                ], 400);
            }

            // Rate limiting check: Limit to 3 QR creations per 15 mins per order
            $historyCount = DB::table('order_payment_history')
                ->where('order_id', $orderId)
                ->where('action_type', 'QR_GENERATED')
                ->where('created_at', '>=', now()->subMinutes(15))
                ->count();

            if ($historyCount >= 3) {
                return response()->json([
                    'success' => false,
                    'error_code' => 'RATE_LIMIT_EXCEEDED',
                    'message' => 'QR generation limit reached. Please wait a few minutes.'
                ], 429);
            }

            // Reuse active QR if still valid
            $expiryAt = isset($order['qr_expiry_at']) ? (int)$order['qr_expiry_at'] : 0;
            if ($paymentStatus === 'QR_GENERATED' && $expiryAt > time() && !empty($order['razorpay_qr_id'])) {
                return response()->json([
                    'success' => true,
                    'message' => 'Active QR Code retrieved.',
                    'data' => [
                        'qr_id' => $order['razorpay_qr_id'],
                        'image_url' => $order['active_payment_session']['qr_image_url'] ?? '',
                        'payment_amount' => (float)$order['locked_payment_amount'],
                        'expires_at' => $expiryAt
                    ]
                ]);
            }

            // Calculate amount dynamically from backend order record (tamper-proof)
            $subTotal = isset($order['subTotal']) ? (float)$order['subTotal'] : 0.0;
            $deliveryCharge = isset($order['deliveryCharge']) ? (float)$order['deliveryCharge'] : 0.0;
            $tip = isset($order['tip_amount']) ? (float)$order['tip_amount'] : 0.0;
            $discount = isset($order['discount']) ? (float)$order['discount'] : 0.0;
            $tax = 0.0;
            if (isset($order['tax_label']) && isset($order['tax'])) {
                $tax = (float)$order['tax'];
            }
            // Wait, let's verify if there is an override total
            $totalAmount = $subTotal + $deliveryCharge + $tip + $tax - $discount;
            if ($totalAmount <= 0) {
                $totalAmount = isset($order['totalAmount']) ? (float)$order['totalAmount'] : 0.0;
            }

            if ($totalAmount <= 0) {
                return response()->json([
                    'success' => false,
                    'error_code' => 'INVALID_AMOUNT',
                    'message' => 'Order total is zero or invalid.'
                ], 400);
            }

            $amountInPaise = round($totalAmount * 100);
            $expirySeconds = 600; // 10 minutes
            $expiresAtTimestamp = time() + $expirySeconds;

            $client = $this->getRazorpayClient();
            $qrData = $client->qrCode->create([
                'type' => 'upi_qr',
                'name' => 'Foodie Order #' . substr($orderId, -6),
                'usage' => 'single_use',
                'fixed_amount' => true,
                'payment_amount' => $amountInPaise,
                'description' => 'Payment for order ' . $orderId,
                'close_by' => $expiresAtTimestamp,
                'notes' => [
                    'order_id' => $orderId,
                    'driver_id' => $driverId
                ]
            ]);

            $qrId = $qrData['id'];
            $qrImageUrl = $qrData['image_url'];

            // Build active payment session
            $session = [
                'session_id' => (string)Str::uuid(),
                'created_at' => time(),
                'expires_at' => $expiresAtTimestamp,
                'qr_id' => $qrId,
                'qr_image_url' => $qrImageUrl,
                'status' => 'QR_GENERATED'
            ];

            // Update Firestore document
            $updateData = [
                'payment_status' => 'QR_GENERATED',
                'razorpay_qr_id' => $qrId,
                'locked_payment_amount' => $totalAmount,
                'qr_generated_at' => time(),
                'qr_expiry_at' => $expiresAtTimestamp,
                'active_payment_session' => $session
            ];

            FirestoreHelper::setDocument("restaurant_orders/{$orderId}", $updateData);

            // Audit Log
            $this->logHistory($orderId, 'QR_GENERATED', $paymentStatus, 'QR_GENERATED', 'driver', $driverId, [
                'qr_id' => $qrId,
                'amount' => $totalAmount
            ]);

            return response()->json([
                'success' => true,
                'message' => 'QR Code successfully generated.',
                'data' => [
                    'qr_id' => $qrId,
                    'image_url' => $qrImageUrl,
                    'payment_amount' => $totalAmount,
                    'expires_at' => $expiresAtTimestamp
                ]
            ]);

        } catch (\Exception $e) {
            Log::error("QR Generation failed: " . $e->getMessage());
            return response()->json([
                'success' => false,
                'error_code' => 'QR_GENERATION_FAILED',
                'message' => 'Failed to generate QR Code. ' . $e->getMessage()
            ], 500);
        }
    }

    public function collectCash(Request $request)
    {
        $request->validate([
            'order_id' => 'required|string',
            'driver_id' => 'required|string',
        ]);

        $orderId = $request->order_id;
        $driverId = $request->driver_id;

        try {
            $order = FirestoreHelper::getDocument("restaurant_orders/{$orderId}");
            if (!$order) {
                return response()->json([
                    'success' => false,
                    'error_code' => 'ORDER_NOT_FOUND',
                    'message' => 'Order not found.'
                ], 404);
            }

            // Verify order belongs to driver
            $assignedDriverId = $order['driverID'] ?? ($order['driverId'] ?? null);
            if ($assignedDriverId !== $driverId) {
                return response()->json([
                    'success' => false,
                    'error_code' => 'UNAUTHORIZED_DRIVER',
                    'message' => 'Order is not assigned to this driver.'
                ], 403);
            }

            $paymentStatus = $order['payment_status'] ?? 'PENDING';
            if ($paymentStatus === 'PAYMENT_RECEIVED') {
                return response()->json([
                    'success' => true,
                    'message' => 'Cash already collected / Payment already received.'
                ]);
            }

            $orderStatus = $order['status'] ?? '';
            if ($orderStatus === 'DELIVERED') {
                return response()->json([
                    'success' => false,
                    'error_code' => 'ORDER_DELIVERED',
                    'message' => 'Order has already been completed.'
                ], 400);
            }

            // Update Firestore document
            $updateData = [
                'payment_status' => 'PAYMENT_RECEIVED',
                'payment_method' => 'cod',
                'payment_received_at' => time()
            ];

            FirestoreHelper::setDocument("restaurant_orders/{$orderId}", $updateData);

            // Audit Log
            $this->logHistory($orderId, 'CASH_COLLECTED', $paymentStatus, 'PAYMENT_RECEIVED', 'driver', $driverId);

            return response()->json([
                'success' => true,
                'message' => 'Cash marked as collected successfully.',
                'data' => [
                    'payment_status' => 'PAYMENT_RECEIVED',
                    'payment_method' => 'cod'
                ]
            ]);

        } catch (\Exception $e) {
            Log::error("Cash collection update failed: " . $e->getMessage());
            return response()->json([
                'success' => false,
                'error_code' => 'CASH_COLLECTION_FAILED',
                'message' => 'Failed to mark cash as collected. ' . $e->getMessage()
            ], 500);
        }
    }

    public function completeDelivery(Request $request)
    {
        $request->validate([
            'order_id' => 'required|string',
            'driver_id' => 'required|string',
        ]);

        $orderId = $request->order_id;
        $driverId = $request->driver_id;

        try {
            $order = FirestoreHelper::getDocument("restaurant_orders/{$orderId}");
            if (!$order) {
                return response()->json([
                    'success' => false,
                    'error_code' => 'ORDER_NOT_FOUND',
                    'message' => 'Order not found.'
                ], 404);
            }

            // Verify order belongs to driver
            $assignedDriverId = $order['driverID'] ?? ($order['driverId'] ?? null);
            if ($assignedDriverId !== $driverId) {
                return response()->json([
                    'success' => false,
                    'error_code' => 'UNAUTHORIZED_DRIVER',
                    'message' => 'Order is not assigned to this driver.'
                ], 403);
            }

            // Validate status rules
            $paymentStatus = $order['payment_status'] ?? 'PENDING';
            if ($paymentStatus !== 'PAYMENT_RECEIVED') {
                return response()->json([
                    'success' => false,
                    'error_code' => 'PAYMENT_NOT_RECEIVED',
                    'message' => 'Cannot complete delivery. Payment has not been verified.'
                ], 400);
            }

            $orderStatus = $order['status'] ?? '';
            if ($orderStatus === 'DELIVERED') {
                return response()->json([
                    'success' => true,
                    'message' => 'Order is already marked as delivered.'
                ]);
            }

            // Update Firestore document
            $updateData = [
                'status' => 'DELIVERED',
                'payment_completed_by_driver' => true,
                'active_payment_session' => null // Clean up payment session state
            ];

            FirestoreHelper::setDocument("restaurant_orders/{$orderId}", $updateData);

            // Audit Log
            $this->logHistory($orderId, 'DELIVERED', $orderStatus, 'DELIVERED', 'driver', $driverId);

            return response()->json([
                'success' => true,
                'message' => 'Delivery completed successfully.',
                'data' => [
                    'order_status' => 'DELIVERED'
                ]
            ]);

        } catch (\Exception $e) {
            Log::error("Delivery completion failed: " . $e->getMessage());
            return response()->json([
                'success' => false,
                'error_code' => 'DELIVERY_COMPLETION_FAILED',
                'message' => 'Failed to complete delivery. ' . $e->getMessage()
            ], 500);
        }
    }

    public function checkPaymentStatus($orderId)
    {
        try {
            $order = FirestoreHelper::getDocument("restaurant_orders/{$orderId}");
            if (!$order) {
                return response()->json([
                    'success' => false,
                    'error_code' => 'ORDER_NOT_FOUND',
                    'message' => 'Order not found.'
                ], 404);
            }

            return response()->json([
                'success' => true,
                'message' => 'Payment status fetched.',
                'data' => [
                    'order_id' => $orderId,
                    'payment_status' => $order['payment_status'] ?? 'PENDING',
                    'payment_method' => $order['payment_method'] ?? '',
                    'order_status' => $order['status'] ?? ''
                ]
            ]);

        } catch (\Exception $e) {
            return response()->json([
                'success' => false,
                'error_code' => 'STATUS_FETCH_FAILED',
                'message' => 'Failed to fetch status.'
            ], 500);
        }
    }

    public function handleWebhook(Request $request)
    {
        $signature = $request->header('X-Razorpay-Signature');
        $webhookSecret = $this->getWebhookSecret();
        $payload = $request->getContent();

        // 1. Signature validation
        if (!$signature || !$webhookSecret) {
            Log::warning('Webhook signature validation skipped or secret missing.');
            return response()->json(['success' => false, 'message' => 'Unauthorized'], 401);
        }

        $expectedSignature = hash_hmac('sha256', $payload, $webhookSecret);
        if (!hash_equals($expectedSignature, $signature)) {
            Log::error('Razorpay Webhook Signature Mismatch.');
            return response()->json(['success' => false, 'message' => 'Invalid signature'], 401);
        }

        $data = json_decode($payload, true);
        $eventId = $data['id'] ?? null;
        $eventType = $data['event'] ?? null;

        if (!$eventId) {
            return response()->json(['success' => false, 'message' => 'Missing event id'], 400);
        }

        // 2. Idempotency Check
        $exists = DB::table('payment_webhook_logs')->where('event_id', $eventId)->first();
        if ($exists) {
            return response()->json(['success' => true, 'message' => 'Event already processed']);
        }

        // Store webhook payload log
        DB::table('payment_webhook_logs')->insert([
            'event_id' => $eventId,
            'event_type' => $eventType,
            'payload' => $payload,
            'status' => 'pending',
            'created_at' => now(),
            'updated_at' => now()
        ]);

        // 3. Process capture event
        if ($eventType === 'payment.captured' || $eventType === 'qr_code.closed') {
            try {
                $payment = $data['payload']['payment']['entity'] ?? [];
                $orderId = $payment['notes']['order_id'] ?? null;
                $paymentId = $payment['id'] ?? null;
                $amount = isset($payment['amount']) ? ($payment['amount'] / 100) : 0;

                if (!$orderId) {
                    // Try getting order_id from qr_code entity notes if event is qr_code.closed
                    $qrCode = $data['payload']['qr_code']['entity'] ?? [];
                    $orderId = $qrCode['notes']['order_id'] ?? null;
                }

                if (!$orderId) {
                    DB::table('payment_webhook_logs')->where('event_id', $eventId)->update(['status' => 'failed']);
                    return response()->json(['success' => false, 'message' => 'Order reference not found'], 400);
                }

                // Process in a secure transactional flow
                $order = FirestoreHelper::getDocument("restaurant_orders/{$orderId}");
                if (!$order) {
                    DB::table('payment_webhook_logs')->where('event_id', $eventId)->update(['status' => 'failed']);
                    return response()->json(['success' => false, 'message' => 'Firestore order record not found'], 404);
                }

                $lockedAmount = isset($order['locked_payment_amount']) ? (float)$order['locked_payment_amount'] : 0.0;
                $paymentStatus = $order['payment_status'] ?? 'PENDING';

                // Verify capture status
                if ($eventType === 'payment.captured') {
                    // Check if payment captured successfully
                    if ($payment['status'] !== 'captured') {
                        DB::table('payment_webhook_logs')->where('event_id', $eventId)->update(['status' => 'processed']);
                        return response()->json(['success' => true, 'message' => 'Payment status is not captured']);
                    }

                    // Verify amount matches locked amount
                    if (abs($amount - $lockedAmount) > 0.05) {
                        Log::error("Payment amount mismatch. Locked: {$lockedAmount}, Paid: {$amount}");
                        DB::table('payment_webhook_logs')->where('event_id', $eventId)->update(['status' => 'failed']);
                        return response()->json(['success' => false, 'message' => 'Amount mismatch'], 400);
                    }

                    // Update Firestore
                    if ($paymentStatus !== 'PAYMENT_RECEIVED') {
                        $updateData = [
                            'payment_status' => 'PAYMENT_RECEIVED',
                            'payment_method' => 'razorpay',
                            'razorpay_payment_id' => $paymentId,
                            'payment_received_at' => time()
                        ];
                        FirestoreHelper::setDocument("restaurant_orders/{$orderId}", $updateData);
                        $this->logHistory($orderId, 'PAYMENT_SUCCESS', $paymentStatus, 'PAYMENT_RECEIVED', 'system', 'webhook', [
                            'payment_id' => $paymentId,
                            'amount' => $amount
                        ]);
                    }
                }

                // Update webhook log state
                DB::table('payment_webhook_logs')->where('event_id', $eventId)->update([
                    'status' => 'processed',
                    'processed_at' => now()
                ]);

                return response()->json(['success' => true, 'message' => 'Webhook processed successfully']);

            } catch (\Exception $e) {
                Log::error("Failed to process webhook event: " . $e->getMessage());
                DB::table('payment_webhook_logs')->where('event_id', $eventId)->update(['status' => 'failed']);
                return response()->json(['success' => false, 'message' => 'Processing failed: ' . $e->getMessage()], 500);
            }
        }

        // Return success for ignored events
        DB::table('payment_webhook_logs')->where('event_id', $eventId)->update(['status' => 'processed', 'processed_at' => now()]);
        return response()->json(['success' => true, 'message' => 'Event ignored']);
    }
}
