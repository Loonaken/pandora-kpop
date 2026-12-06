<?php

namespace App\Providers;

use Illuminate\Support\Facades\URL;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     *
     * @return void
     */
    public function register()
    {
        //
    }

    /**
     * Bootstrap any application services.
     *
     * @return void
     */
    public function boot()
    {
        // On AWS, CloudFront serves the site over HTTPS and talks to the
        // server over HTTP, so always generate https:// links in production.
        if ($this->app->environment('production')) {
            URL::forceScheme('https');
        }

        if (request()->is('admin*')) {
            config(['session.cookie' => config('session.cookie_admin')]);
            }
            
    }
}
