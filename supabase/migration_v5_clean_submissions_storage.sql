-- ============================================================================
-- MIGRATION V5: Dọn sạch dữ liệu trùng lặp trong `public.submissions.content`
--               và chuẩn hoá lưu trữ Single Source of Truth cho bài làm học sinh:
--   - `submissions.quiz_answers`: lưu duy nhất bộ câu hỏi & đáp án học sinh chọn
--   - `submissions.content`: chỉ lưu metadata gọn (`startedAt`, `note` nếu có)
--   - `submissions.auto_score`, `submit_reason`, `submitted_at`, `interview_*`:
--     giữ vai trò cột chính thức duy nhất
--   - `public.interview_answers`: bảng duy nhất lưu chi tiết câu trả lời vấn đáp
--   - Trigger `guard_submission_fields`: khoá kết quả thi đã nộp để học sinh
--     không thể chỉnh sửa sau khi nộp bài.
-- Chạy script này trong Supabase Dashboard -> SQL Editor -> New Query -> Run.
-- ============================================================================

-- 1. Backfill `quiz_answers` từ `content` cho các bài nộp cũ chưa ghi sang `quiz_answers`
UPDATE public.submissions
SET quiz_answers = jsonb_strip_nulls(
    jsonb_build_object(
        'questionNumbers', CASE
            WHEN jsonb_typeof(content->'questionNumbers') = 'array'
                 AND jsonb_array_length(content->'questionNumbers') > 0
            THEN content->'questionNumbers'
            ELSE NULL
        END,
        'answers', CASE
            WHEN jsonb_typeof(content->'answers') = 'object'
            THEN content->'answers'
            ELSE '{}'::jsonb
        END,
        'trueFalseAnswers', CASE
            WHEN jsonb_typeof(content->'trueFalseAnswers') = 'object'
                 AND content->'trueFalseAnswers' <> '{}'::jsonb
            THEN content->'trueFalseAnswers'
            ELSE NULL
        END
    )
)
WHERE jsonb_typeof(content) = 'object'
  AND (
      quiz_answers IS NULL
      OR quiz_answers = '{}'::jsonb
  )
  AND (
      content ? 'answers'
      OR content ? 'trueFalseAnswers'
      OR content ? 'questionNumbers'
  );

-- 2. Backfill `auto_score`, `submit_reason`, `interview_*` từ `content` nếu cột riêng còn trống
UPDATE public.submissions
SET
    auto_score = COALESCE(
        auto_score,
        CASE
            WHEN (content->>'autoScore') ~ '^[0-9]+(\.[0-9]+)?$'
            THEN (content->>'autoScore')::NUMERIC(5,2)
            ELSE NULL
        END
    ),
    submit_reason = COALESCE(
        submit_reason,
        CASE
            WHEN content->>'submitReason' IN ('manual', 'timeout', 'left_screen')
            THEN content->>'submitReason'
            WHEN (content->>'autoSubmitted')::TEXT = 'true'
            THEN 'timeout'
            ELSE NULL
        END
    ),
    interview_completed = interview_completed
        OR COALESCE((content->>'interviewCompleted')::BOOLEAN, FALSE)
        OR COALESCE((content->>'vivaCompleted')::BOOLEAN, FALSE),
    interview_completed_at = COALESCE(
        interview_completed_at,
        CASE
            WHEN COALESCE(content->>'interviewCompletedAt', content->>'vivaCompletedAt') IS NOT NULL
                 AND COALESCE(content->>'interviewCompletedAt', content->>'vivaCompletedAt') <> ''
            THEN COALESCE(content->>'interviewCompletedAt', content->>'vivaCompletedAt')::TIMESTAMPTZ
            ELSE NULL
        END
    ),
    interview_score = COALESCE(
        interview_score,
        CASE
            WHEN COALESCE(content->>'interviewScore', content->>'vivaScore') ~ '^[0-9]+(\.[0-9]+)?$'
            THEN COALESCE(content->>'interviewScore', content->>'vivaScore')::NUMERIC(5,2)
            ELSE NULL
        END
    ),
    interview_ai_feedback = COALESCE(
        NULLIF(btrim(interview_ai_feedback), ''),
        NULLIF(btrim(COALESCE(content->>'interviewAiSummary', content->>'vivaAiSummary')), '')
    )
WHERE jsonb_typeof(content) = 'object'
  AND (
      content ? 'autoScore'
      OR content ? 'submitReason'
      OR content ? 'autoSubmitted'
      OR content ? 'interviewCompleted'
      OR content ? 'vivaCompleted'
      OR content ? 'interviewCompletedAt'
      OR content ? 'vivaCompletedAt'
      OR content ? 'interviewScore'
      OR content ? 'vivaScore'
      OR content ? 'interviewAiSummary'
      OR content ? 'vivaAiSummary'
  );

-- 3. Backfill `interviewRecords` (nếu có trong `content` cũ) sang bảng `public.interview_answers`
INSERT INTO public.interview_answers (
    submission_id,
    question_number,
    question_text,
    student_answer,
    expected_answer,
    is_correct,
    ai_feedback,
    lecturer_feedback
)
SELECT
    s.id,
    GREATEST(1, COALESCE(NULLIF(rec->>'number', '')::INT, row_num::INT)),
    COALESCE(NULLIF(btrim(rec->>'question'), ''), 'Đang phát triển'),
    NULLIF(btrim(rec->>'studentAnswer'), ''),
    NULLIF(btrim(rec->>'expectedAnswer'), ''),
    CASE
        WHEN rec->>'isCorrect' IN ('true', 'false') THEN (rec->>'isCorrect')::BOOLEAN
        ELSE NULL
    END,
    NULLIF(btrim(rec->>'aiFeedback'), ''),
    NULLIF(btrim(rec->>'lecturerFeedback'), '')
FROM public.submissions s
CROSS JOIN LATERAL jsonb_array_elements(
    CASE
        WHEN jsonb_typeof(s.content->'interviewRecords') = 'array' THEN s.content->'interviewRecords'
        WHEN jsonb_typeof(s.content->'vivaRecords') = 'array' THEN s.content->'vivaRecords'
        ELSE '[]'::jsonb
    END
) WITH ORDINALITY AS t(rec, row_num)
WHERE jsonb_typeof(s.content) = 'object'
  AND (
      jsonb_typeof(s.content->'interviewRecords') = 'array'
      OR jsonb_typeof(s.content->'vivaRecords') = 'array'
  )
ON CONFLICT (submission_id, question_number) DO NOTHING;

-- 4. Dọn sạch các key bị trùng lặp trong `submissions.content`
--    Chỉ giữ lại `startedAt`, `note` (và `text` cho bài tự luận thuần nếu có).
UPDATE public.submissions
SET content = NULLIF(
    content
    - '_methusQuizSubV1'
    - 'answers'
    - 'trueFalseAnswers'
    - 'questionNumbers'
    - 'autoSubmitted'
    - 'submitReason'
    - 'submittedAt'
    - 'autoScore'
    - 'interviewCompleted'
    - 'interviewCompletedAt'
    - 'interviewScore'
    - 'interviewAiSummary'
    - 'interviewRecords'
    - 'vivaCompleted'
    - 'vivaCompletedAt'
    - 'vivaScore'
    - 'vivaAiSummary'
    - 'vivaRecords',
    '{}'::jsonb
)
WHERE jsonb_typeof(content) = 'object';

-- 5. Siết chặt trigger `guard_submission_fields`:
--    - Khi sinh viên INSERT: chặn tự điền điểm/nhận xét chính thức.
--    - Khi sinh viên UPDATE (lúc hoàn thành vấn đáp): khoá cứng bài làm trắc nghiệm đã nộp
--      (`content`, `quiz_answers`, `auto_score`, `submit_reason`, `submitted_at`, `file_url`),
--      chỉ cho phép chuyển `interview_completed` từ FALSE -> TRUE một lần duy nhất.
CREATE OR REPLACE FUNCTION public.guard_submission_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
BEGIN
    IF auth.uid() IS NOT NULL AND public.current_user_role() = 'student' THEN
        IF TG_OP = 'INSERT' THEN
            NEW.score := NULL;
            NEW.feedback := NULL;
            NEW.interview_score := NULL;
            NEW.interview_ai_feedback := NULL;
        ELSIF TG_OP = 'UPDATE' THEN
            -- Không cho sinh viên sửa bài trắc nghiệm / kết quả đã nộp
            NEW.file_url := OLD.file_url;
            NEW.content := OLD.content;
            NEW.quiz_answers := OLD.quiz_answers;
            NEW.auto_score := OLD.auto_score;
            NEW.submit_reason := OLD.submit_reason;
            NEW.submitted_at := OLD.submitted_at;

            -- Không cho sinh viên sửa điểm & nhận xét của giảng viên / AI
            NEW.score := OLD.score;
            NEW.feedback := OLD.feedback;
            NEW.interview_score := OLD.interview_score;
            NEW.interview_ai_feedback := OLD.interview_ai_feedback;

            -- Chỉ cho phép hoàn thành vấn đáp 1 lần (FALSE -> TRUE), không cho mở lại
            IF OLD.interview_completed = TRUE THEN
                NEW.interview_completed := TRUE;
                NEW.interview_completed_at := OLD.interview_completed_at;
            ELSIF NEW.interview_completed = TRUE THEN
                NEW.interview_completed_at := COALESCE(NEW.interview_completed_at, NOW());
            END IF;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

-- 6. Kiểm tra nhanh kết quả sau migration
SELECT
    id,
    content,
    quiz_answers,
    auto_score,
    submit_reason,
    interview_completed
FROM public.submissions
ORDER BY submitted_at DESC
LIMIT 10;
