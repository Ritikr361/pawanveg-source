<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

/**
 * LOCAL DEMO ONLY - live server par kabhi mat chalana.
 *
 * Ye seeder khaali local database mein ek admin login aur uske saare
 * permission bana deta hai, taaki naya panel chala kar dekha ja sake.
 * Permission ki list routes/web.php se hi padhi jaati hai, isliye koi
 * page 403 nahi dega.
 */
class LocalDemoSeeder extends Seeder
{
    public function run(): void
    {
        // 1. Role
        $roleId = DB::table('role')->insertGetId([
            'role_name'  => 'Admin',
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        // 2. routes/web.php se saare permission:x,y jode nikaalo
        $routesFile = base_path('routes/web.php');
        $contents   = file_get_contents($routesFile);

        preg_match_all("/permission:([A-Za-z0-9_.\\-]+),([A-Za-z0-9_.\\-]+)/", $contents, $m, PREG_SET_ORDER);

        $pairs = [];
        foreach ($m as $match) {
            $pairs[$match[1] . '|' . $match[2]] = ['permission' => $match[1], 'routes' => $match[2]];
        }

        $rows = [];
        foreach ($pairs as $p) {
            $rows[] = [
                'role_id'    => $roleId,
                'permission' => $p['permission'],
                'routes'     => $p['routes'],
                'created_at' => now(),
                'updated_at' => now(),
            ];
        }

        foreach (array_chunk($rows, 200) as $chunk) {
            DB::table('permissions')->insert($chunk);
        }

        // 3. Admin login
        DB::table('users')->insert([
            'name'       => 'Sachin (demo)',
            'email'      => 'admin@demo.local',
            'password'   => Hash::make('Demo@12345'),
            'role_id'    => $roleId,
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        $this->command->info('Role bana (id ' . $roleId . '), ' . count($rows) . ' permission jode.');
        $this->command->info('Login: admin@demo.local / Demo@12345');
    }
}
