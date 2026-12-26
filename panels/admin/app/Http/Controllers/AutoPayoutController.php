<?php

namespace App\Http\Controllers;

// Auto Payout ka panel page (16 Dec 2026).
// Saara data browser se Firestore par aata hai — yahan sirf view.
// Paisa server (firebase/functions/products/autoPayout.js) bhejta hai;
// panel sirf Approve / Rok / khaata manzoor / settings likhta hai.
class AutoPayoutController extends Controller
{
    public function __construct()
    {
        $this->middleware('auth');
    }

    public function index()
    {
        return view('auto_payout.index');
    }
}
