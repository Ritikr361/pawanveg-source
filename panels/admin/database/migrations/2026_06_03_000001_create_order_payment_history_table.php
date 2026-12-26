<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::create('order_payment_history', function (Blueprint $table) {
            $table->id();
            $table->string('order_id');
            $table->string('action_type'); // e.g. QR_GENERATED, CASH_COLLECTED, PAYMENT_SUCCESS, DELIVERED
            $table->string('old_status')->nullable();
            $table->string('new_status')->nullable();
            $table->string('actor_type')->nullable(); // driver, system, admin
            $table->string('actor_id')->nullable();
            $table->longText('metadata')->nullable(); // JSON metadata
            $table->timestamps();
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('order_payment_history');
    }
};
