<?php

namespace Database\Factories;

use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Facades\Hash;

/**
 * @extends Factory<User>
 */
class UserFactory extends Factory
{
    /**
     * Password default untuk factory.
     */
    protected static ?string $password = null;

    /**
     * Define the model's default state.
     *
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'username' => fake()->unique()->userName(),
            'nama_lengkap' => fake()->name(),
            'jenis_kelamin' => fake()->randomElement(['Laki-laki', 'Perempuan']),
            'kota_asal' => fake()->city(),
            'nomor_hp' => fake()->numerify('08##########'),
            'email' => fake()->unique()->safeEmail(),
            'role' => 'karyawan',
            'password' => static::$password ??= Hash::make('password'),
        ];
    }

    /**
     * State untuk pengguna dengan role admin_manager.
     */
    public function admin(): static
    {
        return $this->state(fn (array $attributes) => [
            'role' => 'admin_manager',
        ]);
    }

    /**
     * State untuk pengguna dengan role karyawan.
     */
    public function karyawan(): static
    {
        return $this->state(fn (array $attributes) => [
            'role' => 'karyawan',
        ]);
    }
}
