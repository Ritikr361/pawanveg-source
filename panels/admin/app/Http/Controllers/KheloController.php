<?php

namespace App\Http\Controllers;

// Khelo & Jeeto + Creator Club ke panel page (16 Oct 2026).
// Saara data browser se Firestore par aata hai — yahan sirf view lautate hain.
class KheloController extends Controller
{
    public function __construct()
    {
        $this->middleware('auth');
    }

    public function index()
    {
        return view('khelo.dashboard');
    }

    public function reels()
    {
        return view('khelo.reels');
    }

    public function coins()
    {
        return view('khelo.coins');
    }

    public function inaam()
    {
        return view('khelo.inaam');
    }

    public function settings()
    {
        return view('khelo.settings');
    }
}
