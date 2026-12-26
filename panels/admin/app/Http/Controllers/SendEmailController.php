<?php

namespace App\Http\Controllers;

use App\Mail\SetEmailData;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Mail;
use Redirect;

class SendEmailController extends Controller
{
    public function __construct()
    {
    }


    function sendMail(Request $request)
    {
        // SURAKSHA + MAZBOOTI (20 Aug 2026):
        // Pehle yahan koi jaanch nahi thi - field na hone par 500 error aata tha,
        // aur recipients ki koi seema nahi thi (ek hi call se sainkdon mail).
        // Route par ab 'auth' + throttle bhi laga hai (routes/web.php dekho).
        $data = $request->validate([
            'subject'      => 'required|string|max:200',
            'message'      => 'required|string|max:20000',
            'recipients'   => 'required',
            'recipients.*' => 'email',
        ]);

        $recipients = is_array($data['recipients']) ? $data['recipients'] : [$data['recipients']];

        // Ek baar me 10 se zyada nahi - bulk spam ki rok.
        if (count($recipients) > 10) {
            return response()->json(['failed' => 'ek baar me 10 se zyada nahi'], 422);
        }

        foreach ($recipients as $to) {
            if (!filter_var($to, FILTER_VALIDATE_EMAIL)) {
                return response()->json(['failed' => 'galat email: ' . $to], 422);
            }
        }

        try {
            Mail::to($recipients)->send(new SetEmailData($data['subject'], $data['message']));
        } catch (\Exception $e) {
            \Log::error('sendMail failed: ' . $e->getMessage());
            return response()->json(['failed' => $e->getMessage()], 500);
        }

        return "email sent successfully!";
    }
}

?>