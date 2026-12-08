-- Samay v2.7 Optional Seed Enhancement for Avatar Engine v2
-- Safe and idempotent. Existing users keep their saved avatar_config untouched;
-- new registrations receive richer starter variety across outfits, face shapes, and eyewear.

create or replace function public.default_avatar_config(seed_id uuid)
returns jsonb
language plpgsql
immutable
set search_path = ''
as $$
declare
  clean_hex text;
  b0 int;
  b1 int;
  b2 int;
  b3 int;
  b4 int;
  b5 int;
  genders text[] := array['male', 'female', 'neutral'];
  face_shapes text[] := array['balanced', 'round', 'square', 'heart'];
  skins text[] := array[
    '#FAD6BF', '#F0C0A0', '#E0A882', '#C88A60', '#A66D46', '#7F4E2E', '#57331D'
  ];
  male_hairs text[] := array['shortCrop', 'spiky', 'sidePart', 'curtainBangs', 'undercutFade', 'curly', 'buzz'];
  female_hairs text[] := array['longStraight', 'wavyShoulder', 'ponytail', 'bob', 'bun', 'curtainBangs', 'braids'];
  neutral_hairs text[] := array['sidePart', 'curtainBangs', 'curly', 'wavyShoulder', 'bob', 'shortCrop'];
  hair_colors text[] := array[
    '#1A1D24', '#3B261D', '#6B4226', '#8C3B2B', '#C89238', '#4F5666'
  ];
  shirt_styles text[] := array['crewTee', 'collarPolo', 'hoodie', 'vNeck', 'sweater', 'varsityJacket'];
  shirt_colors text[] := array[
    '#0070F3', '#10B981', '#F97316', '#8B5CF6', '#E11D48', '#0F766E', '#334155'
  ];
  eye_styles text[] := array['classic', 'happy', 'sparkle'];
  bg_colors text[] := array[
    '#E8F1FE', '#ECFDF5', '#FFF7ED', '#F5F3FF', '#F0FDFA'
  ];
  chosen_gender text;
  chosen_hair text;
begin
  clean_hex := replace(coalesce(seed_id::text, '000000000000'), '-', '');
  b0 := ('x' || substr(clean_hex, 1, 2))::bit(8)::int;
  b1 := ('x' || substr(clean_hex, 3, 2))::bit(8)::int;
  b2 := ('x' || substr(clean_hex, 5, 2))::bit(8)::int;
  b3 := ('x' || substr(clean_hex, 7, 2))::bit(8)::int;
  b4 := ('x' || substr(clean_hex, 9, 2))::bit(8)::int;
  b5 := ('x' || substr(clean_hex, 11, 2))::bit(8)::int;

  chosen_gender := genders[1 + (b0 % 3)];
  if chosen_gender = 'male' then
    chosen_hair := male_hairs[1 + (b2 % array_length(male_hairs, 1))];
  elsif chosen_gender = 'female' then
    chosen_hair := female_hairs[1 + (b2 % array_length(female_hairs, 1))];
  else
    chosen_hair := neutral_hairs[1 + (b2 % array_length(neutral_hairs, 1))];
  end if;

  return jsonb_build_object(
    'v', 2,
    'gender', chosen_gender,
    'faceShape', face_shapes[1 + ((b0 + b2) % array_length(face_shapes, 1))],
    'skinColor', skins[1 + (b1 % array_length(skins, 1))],
    'hairStyle', chosen_hair,
    'hairColor', hair_colors[1 + (b3 % array_length(hair_colors, 1))],
    'shirtStyle', shirt_styles[1 + (b4 % array_length(shirt_styles, 1))],
    'shirtColor', shirt_colors[1 + (b5 % array_length(shirt_colors, 1))],
    'eyeStyle', eye_styles[1 + ((b3 + b4) % array_length(eye_styles, 1))],
    'mouthStyle', 'smile',
    'eyewear', case when (b0 + b5) % 5 = 0 then 'rectGlasses' else 'none' end,
    'earwear', case when (b2 + b4) % 7 = 0 then 'headphones' else 'none' end,
    'bgColor', bg_colors[1 + ((b1 + b4) % array_length(bg_colors, 1))]
  );
end;
$$;
