-- Deploy after the API stops reading the retired student column.
-- Keep wallet, assessment, learning and chapter records unchanged.
BEGIN;
UPDATE public.player_saves
SET payload = (payload - ARRAY['unlocked_towers', 'tech_ranks', 'has_stateful_inspection', 'tower_level']::text[])
              #- '{student,tower_level}'
WHERE jsonb_typeof(payload) = 'object'
  AND (payload ?| ARRAY['unlocked_towers', 'tech_ranks', 'has_stateful_inspection', 'tower_level']
       OR payload #> '{student,tower_level}' IS NOT NULL);

ALTER TABLE public.students DROP COLUMN IF EXISTS tower_level;
COMMIT;
