-- ============================================================================
-- MIGRATION V2: HỖ TRỢ CÂU HỎI ĐÚNG/SAI & LƯU BÀI LÀM VẤN ĐÁP (KHÔNG MẤT DỮ LIỆU)
-- Chạy file này trong Supabase SQL Editor.
-- Hỗ trợ an toàn cho cả DB bản cũ lẫn DB đã chạy bản viva_answers trước đó.
-- ============================================================================

-- 0. Nếu DB trước đó đã tạo các cột/bảng tên `viva_*` thì tự động đổi sang `interview_*`
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'submissions' AND column_name = 'viva_completed'
    ) AND NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'submissions' AND column_name = 'interview_completed'
    ) THEN
        ALTER TABLE public.submissions RENAME COLUMN viva_completed TO interview_completed;
    END IF;

    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'submissions' AND column_name = 'viva_completed_at'
    ) AND NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'submissions' AND column_name = 'interview_completed_at'
    ) THEN
        ALTER TABLE public.submissions RENAME COLUMN viva_completed_at TO interview_completed_at;
    END IF;

    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'submissions' AND column_name = 'viva_score'
    ) AND NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'submissions' AND column_name = 'interview_score'
    ) THEN
        ALTER TABLE public.submissions RENAME COLUMN viva_score TO interview_score;
    END IF;

    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'submissions' AND column_name = 'viva_ai_feedback'
    ) AND NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'submissions' AND column_name = 'interview_ai_feedback'
    ) THEN
        ALTER TABLE public.submissions RENAME COLUMN viva_ai_feedback TO interview_ai_feedback;
    END IF;

    IF EXISTS (
        SELECT 1 FROM information_schema.tables
        WHERE table_schema = 'public' AND table_name = 'viva_answers'
    ) AND NOT EXISTS (
        SELECT 1 FROM information_schema.tables
        WHERE table_schema = 'public' AND table_name = 'interview_answers'
    ) THEN
        ALTER TABLE public.viva_answers RENAME TO interview_answers;
    END IF;
END $$;

DROP FUNCTION IF EXISTS public.guard_viva_answer_fields() CASCADE;
DROP FUNCTION IF EXISTS public.is_viva_submission_owner(UUID) CASCADE;
DROP FUNCTION IF EXISTS public.is_viva_submission_lecturer(UUID) CASCADE;

-- 1. Mở rộng bảng assignments để lưu danh sách câu hỏi JSONB (gồm single_choice & true_false)
ALTER TABLE public.assignments
    ADD COLUMN IF NOT EXISTS questions JSONB NOT NULL DEFAULT '[]'::jsonb;

-- 2. Mở rộng bảng submissions để lưu đáp án, điểm tự động và trạng thái/điểm vấn đáp
ALTER TABLE public.submissions
    ADD COLUMN IF NOT EXISTS quiz_answers JSONB NOT NULL DEFAULT '{}'::jsonb,
    ADD COLUMN IF NOT EXISTS auto_score NUMERIC(5,2) CHECK (auto_score IS NULL OR auto_score >= 0),
    ADD COLUMN IF NOT EXISTS submit_reason VARCHAR(30)
        CHECK (submit_reason IS NULL OR submit_reason IN ('manual', 'timeout', 'left_screen')),
    ADD COLUMN IF NOT EXISTS interview_completed BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS interview_completed_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS interview_score NUMERIC(5,2) CHECK (interview_score IS NULL OR interview_score >= 0),
    ADD COLUMN IF NOT EXISTS interview_ai_feedback TEXT;

-- 3. Tạo bảng interview_answers lưu chi tiết từng câu hỏi & câu trả lời vấn đáp của học sinh
CREATE TABLE IF NOT EXISTS public.interview_answers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    submission_id UUID NOT NULL REFERENCES public.submissions(id) ON DELETE CASCADE,
    question_number INT NOT NULL CHECK (question_number > 0),
    question_text TEXT NOT NULL,
    student_answer TEXT,
    expected_answer TEXT,
    is_correct BOOLEAN,
    ai_feedback TEXT,
    lecturer_feedback TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT uq_interview_submission_question UNIQUE (submission_id, question_number)
);

CREATE INDEX IF NOT EXISTS idx_interview_answers_submission_id
    ON public.interview_answers(submission_id);

DROP TRIGGER IF EXISTS trg_viva_answers_set_updated_at ON public.interview_answers;
DROP TRIGGER IF EXISTS trg_interview_answers_set_updated_at ON public.interview_answers;
CREATE TRIGGER trg_interview_answers_set_updated_at
    BEFORE UPDATE ON public.interview_answers
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- 4. Hàm helper RLS cho bảng interview_answers
CREATE OR REPLACE FUNCTION public.is_interview_submission_owner(p_submission_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.submissions s
        WHERE s.id = p_submission_id
          AND s.student_id = auth.uid()
    );
$$;

CREATE OR REPLACE FUNCTION public.is_interview_submission_lecturer(p_submission_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.submissions s
        WHERE s.id = p_submission_id
          AND public.is_assignment_lecturer(s.assignment_id)
    );
$$;

-- 5. Cập nhật trigger bảo vệ trường chấm điểm trên submissions và interview_answers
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
            NEW.score := OLD.score;
            NEW.feedback := OLD.feedback;
            NEW.interview_score := OLD.interview_score;
            NEW.interview_ai_feedback := OLD.interview_ai_feedback;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.guard_interview_answer_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
BEGIN
    IF auth.uid() IS NOT NULL AND public.current_user_role() = 'student' THEN
        IF TG_OP = 'INSERT' THEN
            NEW.expected_answer := NULL;
            NEW.is_correct := NULL;
            NEW.ai_feedback := NULL;
            NEW.lecturer_feedback := NULL;
        ELSIF TG_OP = 'UPDATE' THEN
            NEW.expected_answer := OLD.expected_answer;
            NEW.is_correct := OLD.is_correct;
            NEW.ai_feedback := OLD.ai_feedback;
            NEW.lecturer_feedback := OLD.lecturer_feedback;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_viva_answers_guard_fields ON public.interview_answers;
DROP TRIGGER IF EXISTS trg_interview_answers_guard_fields ON public.interview_answers;
CREATE TRIGGER trg_interview_answers_guard_fields
    BEFORE INSERT OR UPDATE ON public.interview_answers
    FOR EACH ROW EXECUTE FUNCTION public.guard_interview_answer_fields();

-- 6. RLS & Grants cho bảng interview_answers
ALTER TABLE public.interview_answers ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "viva_answers_select" ON public.interview_answers;
DROP POLICY IF EXISTS "viva_answers_insert" ON public.interview_answers;
DROP POLICY IF EXISTS "viva_answers_update" ON public.interview_answers;
DROP POLICY IF EXISTS "viva_answers_delete_lecturer" ON public.interview_answers;

DROP POLICY IF EXISTS "interview_answers_select" ON public.interview_answers;
CREATE POLICY "interview_answers_select"
    ON public.interview_answers FOR SELECT TO authenticated
    USING (
        public.is_interview_submission_owner(submission_id)
        OR public.is_interview_submission_lecturer(submission_id)
    );

DROP POLICY IF EXISTS "interview_answers_insert" ON public.interview_answers;
CREATE POLICY "interview_answers_insert"
    ON public.interview_answers FOR INSERT TO authenticated
    WITH CHECK (
        public.is_interview_submission_owner(submission_id)
        OR public.is_interview_submission_lecturer(submission_id)
    );

DROP POLICY IF EXISTS "interview_answers_update" ON public.interview_answers;
CREATE POLICY "interview_answers_update"
    ON public.interview_answers FOR UPDATE TO authenticated
    USING (
        public.is_interview_submission_owner(submission_id)
        OR public.is_interview_submission_lecturer(submission_id)
    )
    WITH CHECK (
        public.is_interview_submission_owner(submission_id)
        OR public.is_interview_submission_lecturer(submission_id)
    );

DROP POLICY IF EXISTS "interview_answers_delete_lecturer" ON public.interview_answers;
CREATE POLICY "interview_answers_delete_lecturer"
    ON public.interview_answers FOR DELETE TO authenticated
    USING (public.is_interview_submission_lecturer(submission_id));

GRANT SELECT, INSERT, UPDATE, DELETE ON public.interview_answers TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_interview_submission_owner(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_interview_submission_lecturer(UUID) TO authenticated;
