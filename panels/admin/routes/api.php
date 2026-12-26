<?php

use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| API Routes
|--------------------------------------------------------------------------
|
| Here is where you can register API routes for your application. These
| routes are loaded by the RouteServiceProvider within a group which
| is assigned the "api" middleware group. Enjoy building your API!
|
*/

Route::middleware('auth:sanctum')->get('/user', function (Request $request) {
    return $request->user();
});

Route::post('driver/generate-payment-qr', [App\Http\Controllers\RazorpayQrController::class, 'generateQrCode']);
Route::post('driver/collect-cash', [App\Http\Controllers\RazorpayQrController::class, 'collectCash']);
Route::post('driver/complete-delivery', [App\Http\Controllers\RazorpayQrController::class, 'completeDelivery']);
Route::get('driver/payment-status/{orderId}', [App\Http\Controllers\RazorpayQrController::class, 'checkPaymentStatus']);
Route::post('payment/webhook/razorpay', [App\Http\Controllers\RazorpayQrController::class, 'handleWebhook']);

