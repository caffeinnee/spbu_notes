<?php

namespace Database\Factories;

use App\Models\Note;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Facades\Hash;

/**
 * @extends Factory<Note>
 */
class NoteFactory extends Factory
{
    /**
     * Define the model's default state.
     *
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'user_id' => User::factory(),
            'judul' => fake()->sentence(4),
            'isi' => fake()->paragraphs(3, true),
            'is_pin_locked' => false,
            'pin_hash' => null,
        ];
    }

    /**
     * Catatan terkunci dengan PIN (disimpan sebagai hash bcrypt).
     */
    public function locked(string $pin = '1234'): static
    {
        return $this->state(fn (array $attributes) => [
            'is_pin_locked' => true,
            'pin_hash' => Hash::make($pin),
        ]);
    }
}
