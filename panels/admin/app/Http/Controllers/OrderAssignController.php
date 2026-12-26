<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

/**
 * Order kisi chune hue delivery man ko dena — aur galat aadmi ne le liya ho to
 * badal dena.
 *
 * 21 August 2026.
 *
 * PEHLE KYA THA
 * -------------
 * Orders ki list mein assign wala button sirf tab dikhta tha jab order abhi
 * kisi driver ka tha hi nahi ('Order Accepted' / 'Driver Rejected'), aur wo
 * sirf "poochhta" tha — order us driver ke `orderRequestData` mein daal kar
 * status 'Driver Pending' kar deta tha. Do dikkatein:
 *
 *   1. Galat driver ne order le liya ho to badalne ka koi raasta hi nahi tha.
 *   2. Wo poora kaam BROWSER se hota tha — purane driver ke phone se order
 *      hataye bina, aur bina koi deadline likhe. Driver phone na dekhe to
 *      order wahin atak jaata tha.
 *
 * AB
 * --
 * Browser sirf yahan post karta hai. Panel apna login jaanchta hai aur phir
 * Cloud Function `assignOrderToDriver` ko shared secret ke saath bulata hai.
 * Wahi function purane driver ke phone se order hatata hai, naye ke phone par
 * daalta hai, order par driver likhta hai aur dono ko khabar karta hai —
 * bilkul waise hi jaise driver khud accept karta hai.
 *
 * Isi wajah se delivery man ko naya APK dene ki zaroorat nahi padti.
 *
 * Secret wahi hai jo `deleteUser` ke liye pehle se hai:
 *   panel .env   :  ADMIN_DELETE_SECRET=<lambi random string>
 *   function .env:  wahi value (ADMIN_API_SECRET bhi chalega)
 * Secret kabhi browser tak nahi jaata.
 */
class OrderAssignController extends Controller
{
    public function assign(Request $request)
    {
        $orderId  = trim((string) $request->input('orderId'));
        $driverId = trim((string) $request->input('driverId'));

        if ($orderId === '' || $driverId === '') {
            return response()->json([
                'success' => false,
                'error'   => 'Order aur delivery man dono chunna zaroori hai.',
            ], 422);
        }

        $secret = env('ADMIN_API_SECRET') ?: env('ADMIN_DELETE_SECRET');
        if (empty($secret)) {
            Log::error('ADMIN_DELETE_SECRET / ADMIN_API_SECRET .env mein nahi hai, order assign nahi ho sakta.');
            return response()->json([
                'success' => false,
                'error'   => 'Server taiyar nahi hai (secret set nahi hai).',
            ], 500);
        }

        $projectId = env('FIREBASE_PROJECT_ID');
        if (empty($projectId)) {
            Log::error('FIREBASE_PROJECT_ID .env mein nahi hai.');
            return response()->json([
                'success' => false,
                'error'   => 'Server taiyar nahi hai (project id set nahi hai).',
            ], 500);
        }

        $url = "https://us-central1-{$projectId}.cloudfunctions.net/assignOrderToDriver";

        try {
            $response = Http::timeout(30)
                ->withHeaders(['x-admin-secret' => $secret])
                ->post($url, [
                    'orderId'  => $orderId,
                    'driverId' => $driverId,
                ]);

            $body = $response->json();

            if ($response->successful() && !empty($body['success'])) {
                Log::info(
                    "Order {$orderId} assign kiya gaya driver {$driverId} ko, panel user "
                    . optional(auth()->user())->id
                );
                return response()->json($body);
            }

            $message = $body['error'] ?? 'Order assign nahi ho paya.';
            Log::warning("assignOrderToDriver fail — order {$orderId}, driver {$driverId}: " . json_encode($body));
            return response()->json(['success' => false, 'error' => $message], 502);

        } catch (\Exception $e) {
            Log::error('assignOrderToDriver call fail: ' . $e->getMessage());
            return response()->json([
                'success' => false,
                'error'   => 'Assign wali service tak pahunch nahi paye. Dobara koshish karein.',
            ], 502);
        }
    }
}
