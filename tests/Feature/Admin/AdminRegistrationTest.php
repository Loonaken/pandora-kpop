<?php

namespace Tests\Feature\Admin;

use App\Models\Admin;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AdminRegistrationTest extends TestCase
{
    use RefreshDatabase;

    public function test_guests_cannot_see_admin_registration()
    {
        $this->get('/admin/register')->assertRedirect('/admin/login');
    }

    public function test_guests_cannot_create_admins()
    {
        $this->post('/admin/register', [
            'name' => 'Stranger',
            'email' => 'stranger@example.com',
            'password' => 'password',
            'password_confirmation' => 'password',
        ])->assertRedirect('/admin/login');

        $this->assertDatabaseMissing('admins', ['email' => 'stranger@example.com']);
    }

    public function test_logged_in_admin_can_create_another_admin_and_stays_logged_in()
    {
        $admin = Admin::create([
            'name' => 'Owner',
            'email' => 'owner@example.com',
            'password' => bcrypt('password'),
        ]);

        $this->actingAs($admin, 'admin')
            ->get('/admin/register')
            ->assertOk();

        $this->actingAs($admin, 'admin')
            ->post('/admin/register', [
                'name' => 'Recruiter',
                'email' => 'recruiter@example.com',
                'password' => 'password',
                'password_confirmation' => 'password',
            ])
            ->assertRedirect('/admin/dashboard');

        $this->assertDatabaseHas('admins', ['email' => 'recruiter@example.com']);
        $this->assertAuthenticatedAs($admin, 'admin');
    }
}
