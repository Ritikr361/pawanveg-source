<?php

namespace App\Http\Controllers;

// Driver Mission & Inaam ke panel page (16 Oct 2026).
// Saara data browser se Firestore par aata hai — yahan sirf view lautate hain.
// Ginti aur paisa server (functions/products/driverMission.js) karta hai.
class DriverMissionController extends Controller
{
    public function __construct()
    {
        $this->middleware('auth');
    }

    public function index()
    {
        return view('driver_mission.inaam');
    }

    public function progress()
    {
        return view('driver_mission.progress');
    }

    public function settings()
    {
        return view('driver_mission.settings');
    }
}
