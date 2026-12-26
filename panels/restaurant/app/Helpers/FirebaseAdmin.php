<?php

namespace App\Helpers;

use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

/**
 * Service account se Firebase ke do tarah ke token banata hai:
 *
 *  1. accessToken()  - server (PHP) ke liye. Isse FirestoreHelper apni REST call
 *                      par "Authorization: Bearer ..." bhej sakta hai.
 *                      Pehle bilkul koi authentication nahi bheja jaata tha,
 *                      isliye panel tabhi chalta tha jab Firestore poori duniya
 *                      ke liye khula ho.
 *
 *  2. customToken()  - browser ke liye. Admin jab Laravel mein login karta hai
 *                      to uske liye ek Firebase token banaya jaata hai jisme
 *                      "admin: true" ka nishaan hota hai. Browser us token se
 *                      Firebase mein login karta hai, aur phir Firestore ke
 *                      rules use pehchan lete hain.
 *
 * Yahan koi composer package nahi chahiye - PHP ka openssl hi kaafi hai.
 */
class FirebaseAdmin
{
    /** Service account JSON padho (.env ke FIREBASE_SERVICE_ACCOUNT raste se) */
    protected static function serviceAccount()
    {
        static $cached = null;
        if ($cached !== null) {
            return $cached;
        }

        $path = env('FIREBASE_SERVICE_ACCOUNT');
        if (empty($path)) {
            Log::warning('FIREBASE_SERVICE_ACCOUNT .env mein set nahi hai');
            return $cached = false;
        }

        // Relative raasta diya ho to project ke andar se dhoondo
        if (!file_exists($path)) {
            $try = base_path($path);
            if (file_exists($try)) {
                $path = $try;
            } else {
                Log::warning("Service account file nahi mili: {$path}");
                return $cached = false;
            }
        }

        $json = json_decode(file_get_contents($path), true);
        if (empty($json['client_email']) || empty($json['private_key'])) {
            Log::warning('Service account file mein client_email ya private_key nahi hai');
            return $cached = false;
        }

        return $cached = $json;
    }

    /** base64url - JWT isi mein hota hai */
    protected static function b64u($data)
    {
        return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
    }

    /** Private key se RS256 JWT banao */
    protected static function signJwt(array $claims, $privateKey)
    {
        $header  = self::b64u(json_encode(['alg' => 'RS256', 'typ' => 'JWT']));
        $payload = self::b64u(json_encode($claims));
        $signingInput = $header . '.' . $payload;

        $signature = '';
        if (!openssl_sign($signingInput, $signature, $privateKey, OPENSSL_ALGO_SHA256)) {
            Log::error('JWT sign nahi ho paaya (openssl_sign fail)');
            return null;
        }

        return $signingInput . '.' . self::b64u($signature);
    }

    /**
     * Google se OAuth2 access token lo (Firestore REST ke liye).
     * Ek ghante ka hota hai, isliye 55 minute cache kar lete hain.
     */
    public static function accessToken()
    {
        $sa = self::serviceAccount();
        if ($sa === false) {
            return null;
        }

        return Cache::remember('firebase_access_token', 55 * 60, function () use ($sa) {
            $now = time();
            $jwt = self::signJwt([
                'iss'   => $sa['client_email'],
                'scope' => 'https://www.googleapis.com/auth/datastore https://www.googleapis.com/auth/firebase',
                'aud'   => 'https://oauth2.googleapis.com/token',
                'iat'   => $now,
                'exp'   => $now + 3600,
            ], $sa['private_key']);

            if ($jwt === null) {
                return null;
            }

            $res = Http::asForm()->post('https://oauth2.googleapis.com/token', [
                'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                'assertion'  => $jwt,
            ]);

            if (!$res->successful()) {
                Log::error('Access token nahi mila: ' . $res->body());
                return null;
            }

            return $res->json('access_token');
        });
    }

    /**
     * Browser ke liye Firebase custom token banao.
     * $claims mein jo bhi daalenge woh Firestore rules mein
     * request.auth.token.<naam> se mil jayega.
     */
    public static function customToken($uid, array $claims = [])
    {
        $sa = self::serviceAccount();
        if ($sa === false || empty($uid)) {
            return null;
        }

        $now = time();
        $aud = 'https://identitytoolkit.googleapis.com/google.identity.identitytoolkit.v1.IdentityToolkit';

        $payload = [
            'iss' => $sa['client_email'],
            'sub' => $sa['client_email'],
            'aud' => $aud,
            'iat' => $now,
            'exp' => $now + 3600,
            'uid' => (string) $uid,
        ];

        if (!empty($claims)) {
            $payload['claims'] = $claims;
        }

        return self::signJwt($payload, $sa['private_key']);
    }
}
