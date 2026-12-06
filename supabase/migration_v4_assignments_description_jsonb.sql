-- ============================================================================
-- MIGRATION V4: Chuyển `public.assignments.description` từ TEXT sang JSONB
--               và loại bỏ mảng `questions` bị lưu trùng lặp trong `description`
--               (vì bảng `assignments` đã có sẵn cột `questions JSONB`).
-- Chạy script này trong Supabase Dashboard -> SQL Editor -> New Query -> Run.
-- ============================================================================

-- 1. Helper chuyển TEXT -> JSONB an toàn (hỗ trợ cả JSON hợp lệ lẫn văn bản thuần)
CREATE OR REPLACE FUNCTION pg_temp.safe_assignment_desc_to_jsonb(raw_text TEXT)
RETURNS JSONB
LANGUAGE plpgsql
AS $$
DECLARE
    trimmed TEXT;
BEGIN
    IF raw_text IS NULL THEN
        RETURN NULL;
    END IF;
    trimmed := btrim(raw_text);
    IF trimmed = '' THEN
        RETURN NULL;
    END IF;
    BEGIN
        IF left(trimmed, 1) = '{' THEN
            RETURN trimmed::jsonb;
        END IF;
    EXCEPTION WHEN OTHERS THEN
        -- Không phải JSON hợp lệ -> bọc thành {"note": "..."}
    END;
    RETURN jsonb_build_object('note', trimmed);
END;
$$;

-- 2. Chuyển kiểu cột `public.assignments.description` từ TEXT sang JSONB (nếu chưa phải JSONB)
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM information_schema.columns
        WHERE table_schema = 'public'
          AND table_name = 'assignments'
          AND column_name = 'description'
          AND data_type <> 'jsonb'
    ) THEN
        ALTER TABLE public.assignments
            ALTER COLUMN description TYPE JSONB
            USING pg_temp.safe_assignment_desc_to_jsonb(description);
    END IF;
END;
$$;

-- 3. Đảm bảo không mất câu hỏi cũ: nếu cột `questions` đang rỗng nhưng `description->'questions'`
--    có dữ liệu, chép sang cột `questions` trước khi dọn dẹp `description`.
UPDATE public.assignments
SET questions = description->'questions'
WHERE jsonb_typeof(description) = 'object'
  AND jsonb_typeof(description->'questions') = 'array'
  AND jsonb_array_length(description->'questions') > 0
  AND (
      questions IS NULL
      OR jsonb_typeof(questions) <> 'array'
      OR jsonb_array_length(questions) = 0
  );

-- 4. Xoá key `questions` (trùng lặp) và `_methusExamV1` khỏi `description`
--    để cột `description` gọn gàng, chỉ chứa ghi chú & cấu hình kíp thi.
UPDATE public.assignments
SET description = NULLIF(description - 'questions' - '_methusExamV1', '{}'::jsonb)
WHERE jsonb_typeof(description) = 'object'
  AND (description ? 'questions' OR description ? '_methusExamV1');

-- 5. Kiểm tra nhanh kết quả sau migration
SELECT
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name = 'assignments'
  AND column_name IN ('description', 'questions');
