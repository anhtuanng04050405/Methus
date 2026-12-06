-- ============================================================================
-- MIGRATION V3: CHUYỂN `submissions.content` SANG JSONB
--               & ĐẶT MẶC ĐỊNH `interview_answers.question_text = 'Đang phát triển'`
-- Chạy file này trong Supabase SQL Editor (an toàn, không mất dữ liệu cũ).
-- ============================================================================

-- 1. Chuyển cột `public.submissions.content` từ TEXT sang JSONB
DO $$
DECLARE
    v_data_type TEXT;
BEGIN
    SELECT data_type
    INTO v_data_type
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'submissions'
      AND column_name = 'content';

    IF v_data_type IS NOT NULL AND v_data_type <> 'jsonb' THEN
        ALTER TABLE public.submissions
            ALTER COLUMN content TYPE JSONB
            USING (
                CASE
                    WHEN content IS NULL OR BTRIM(content) = '' THEN NULL
                    WHEN LEFT(BTRIM(content), 1) IN ('{', '[') THEN
                        content::jsonb
                    ELSE
                        jsonb_build_object('text', content)
                END
            );
    END IF;
END $$;

-- 2. Đặt giá trị mặc định cho `public.interview_answers.question_text`
ALTER TABLE public.interview_answers
    ALTER COLUMN question_text SET DEFAULT 'Đang phát triển';

-- Cập nhật các dòng cũ đang có tiêu đề tạm sang 'Đang phát triển'
UPDATE public.interview_answers
SET question_text = 'Đang phát triển'
WHERE question_text LIKE 'Giải thích & bảo vệ bài làm:%';
