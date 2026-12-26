<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

/**
 * Deletes a Firebase Auth account on behalf of the panel.
 *
 * WHY THIS EXISTS
 *
 * Six panel pages (drivers, deliveryman, employee, restaurants, vendors and
 * settings/users) used to call the deleteUser Cloud Function straight from the
 * browser:
 *
 *     jQuery.ajax({ url: 'https://us-central1-<project>.cloudfunctions.net/deleteUser',
 *                   method: 'POST', data: { data: { uid: ... } } });
 *
 * with no credentials of any kind. That is why the Cloud Function had no check
 * either - it could not have had one, because the panel had nothing to prove.
 * The result was that anybody on the internet who knew the URL could delete any
 * account in the project.
 *
 * The browser now posts here instead. Laravel's own login is checked first
 * (see the 'auth' middleware on the route), and this controller forwards the
 * request to the Cloud Function with a shared secret. The secret lives in the
 * panel's .env and is never sent to the browser.
 *
 * SETUP - both values must match:
 *   panel .env :  ADMIN_DELETE_SECRET=<a long random string>
 *   function   :  firebase functions:config:set admin.delete_secret="<same string>"
 */
class AuthUserDeleteController extends Controller
{
    public function deleteAuthUser(Request $request)
    {
        $uid = trim((string) $request->input('uid'));

        if ($uid === '') {
            return response()->json(['success' => false, 'error' => 'uid is required'], 422);
        }

        $secret = env('ADMIN_DELETE_SECRET');
        if (empty($secret)) {
            Log::error('ADMIN_DELETE_SECRET is not set in .env, cannot delete auth user.');
            return response()->json([
                'success' => false,
                'error'   => 'Server is not configured for account deletion.',
            ], 500);
        }

        $projectId = env('FIREBASE_PROJECT_ID');
        if (empty($projectId)) {
            Log::error('FIREBASE_PROJECT_ID is not set in .env.');
            return response()->json([
                'success' => false,
                'error'   => 'Server is not configured for account deletion.',
            ], 500);
        }

        $url = "https://us-central1-{$projectId}.cloudfunctions.net/deleteUser";

        try {
            $response = Http::timeout(30)
                ->withHeaders(['x-admin-secret' => $secret])
                ->post($url, ['data' => ['uid' => $uid]]);

            $body = $response->json();

            if ($response->successful()) {
                Log::info("Auth user {$uid} deleted by panel user " . optional(auth()->user())->id);
                return response()->json(['success' => true, 'result' => $body['result'] ?? 'deleted']);
            }

            $message = $body['error']['message'] ?? 'Could not delete the account.';
            Log::warning("deleteUser failed for {$uid}: " . json_encode($body));
            return response()->json(['success' => false, 'error' => $message], 502);

        } catch (\Exception $e) {
            Log::error('deleteUser call failed: ' . $e->getMessage());
            return response()->json([
                'success' => false,
                'error'   => 'Could not reach the delete service.',
            ], 502);
        }
    }
}
