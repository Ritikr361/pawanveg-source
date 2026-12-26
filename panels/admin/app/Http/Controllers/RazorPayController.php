<?php
/**
 * File name: RazorPayController.php
 * Last modified: 2022.03.08 at 16:03:23
 * Author: Siddhi infosoft
 * Copyright (c) 2020
 */

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Flash;
use Razorpay\Api\Api;
use Response;

class RazorPayController extends Controller
{


    public function __init()
    {

    }

    /**
     * Creates a Razorpay order for the apps.
     *
     * Three things were fixed here.
     *
     * 1. THE SECRET NOW COMES FROM .env WHEN IT IS SET THERE.
     *    The apps read razorpayKey/razorpaySecret out of the Firestore
     *    'settings/razorpaySettings' document and posted both to this endpoint.
     *    That document is readable without any login, so the live secret is
     *    effectively public, and a copy of it also sits inside every installed
     *    app.
     *
     *    If RAZORPAY_KEY / RAZORPAY_SECRET are present in .env they are used and
     *    whatever the app posted is ignored. Once that is in place the secret
     *    can be deleted from Firestore and no app update is needed - the apps
     *    will simply post an empty value that is ignored anyway.
     *
     *    If .env does not carry them, the posted values are still used, exactly
     *    as before, so deploying this change on its own breaks nothing.
     *
     * 2. THE CATCH NEVER CAUGHT ANYTHING.
     *    It was written as `catch(Exception $e)` inside a namespaced file, so
     *    PHP looked for App\Http\Controllers\Exception, which does not exist.
     *    Any Razorpay error therefore escaped as an uncaught exception and the
     *    app received a 500 with an HTML error page instead of a JSON message.
     *    It is `\Exception` now.
     *
     * 3. MISSING INPUT IS REPORTED PROPERLY.
     *    $input['amount'] and friends were read without checking, so a bad
     *    request produced a PHP notice and a broken response.
     */
    public function createOrderid(Request $request)
    {
        $input = $request->all();

        $amount    = $input['amount'] ?? null;
        $receiptId = $input['receipt_id'] ?? null;
        $currency  = $input['currency'] ?? 'INR';

        if (empty($amount) || empty($receiptId)) {
            return response()->json(['failed' => 'amount and receipt_id are required'], 422);
        }

        // .env wins; the values posted by the app are only a fallback.
        $razorpayKey    = env('RAZORPAY_KEY') ?: ($input['razorpaykey'] ?? null);
        $razorpaySecret = env('RAZORPAY_SECRET') ?: ($input['razorPaySecret'] ?? null);

        if (empty($razorpayKey) || empty($razorpaySecret)) {
            return response()->json(['failed' => 'Razorpay credentials are not configured'], 500);
        }

        try {
            $client = new Api($razorpayKey, $razorpaySecret);

            $order = $client->order->create([
                'receipt'  => $receiptId,
                'amount'   => $amount,   // amount in the smallest currency unit
                'currency' => $currency,
            ]);

            $attributes = $this->getProtectedValue($order, 'attributes');
            return response()->json($attributes);

        } catch (\Exception $e) {
            \Log::error('Razorpay createOrderid failed: ' . $e->getMessage());
            return response()->json(['failed' => $e->getMessage()], 500);
        }
    }

    public function getProtectedValue($obj, $name) {
      $array = (array)$obj;
      $prefix = chr(0).'*'.chr(0);
      return $array[$prefix.$name];
    }

}
