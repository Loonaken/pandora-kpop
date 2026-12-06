<?php

namespace Database\Seeders;

use Illuminate\Database\Console\Seeds\WithoutModelEvents;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

class AdminSeeder extends Seeder
{
    /**
     * Run the database seeds.
     *
     * @return void
     */
    public function run()
    {
        DB::table('admins')->insert([
            'name'=>'test',
            'email'=>'test@test.com',
            // 本番では環境変数 ADMIN_SEED_PASSWORD を使う（公開サイトで既知のパスワードを避けるため）
            'password'=>Hash::make(env('ADMIN_SEED_PASSWORD', 'password123')),
            'created_at'=>'2022/12/24 12:18:11'
    ]);
    }
}
