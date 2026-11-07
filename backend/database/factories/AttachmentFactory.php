<?php

namespace Database\Factories;

use App\Models\Attachment;
use App\Models\Note;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Str;

/**
 * @extends Factory<Attachment>
 */
class AttachmentFactory extends Factory
{
    /**
     * Define the model's default state.
     *
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        $filename = fake()->word() . '.jpg';

        return [
            'note_id' => Note::factory(),
            'nama_file' => $filename,
            'path_file' => 'attachments/' . Str::uuid() . '_' . $filename,
            'jenis_file' => 'foto',
            'mime_type' => 'image/jpeg',
            'ukuran_file' => fake()->numberBetween(50000, 2000000),
        ];
    }

    /**
     * Lampiran berupa foto.
     */
    public function foto(): static
    {
        $filename = fake()->word() . '.jpg';

        return $this->state(fn (array $attributes) => [
            'nama_file' => $filename,
            'path_file' => 'attachments/' . Str::uuid() . '_' . $filename,
            'jenis_file' => 'foto',
            'mime_type' => 'image/jpeg',
        ]);
    }

    /**
     * Lampiran berupa dokumen.
     */
    public function dokumen(): static
    {
        $filename = fake()->word() . '.pdf';

        return $this->state(fn (array $attributes) => [
            'nama_file' => $filename,
            'path_file' => 'attachments/' . Str::uuid() . '_' . $filename,
            'jenis_file' => 'dokumen',
            'mime_type' => 'application/pdf',
        ]);
    }
}
