-- ============================================================================
-- MIGRATION V2: HỖ TRỢ CÂU HỎI ĐÚNG/SAI & LƯU BÀI LÀM VẤN ĐÁP (KHÔNG MẤT DỮ LIỆU)
-- Chạy file này trong Supabase SQL Editor nếu DB đã tạo từ schema.sql trước đó.
-- ============================================================================

-- 1. Mở rộng bảng assignments để lưu danh sách câu hỏi JSONB (gồm single_choice & true_false)
ALTER TABLE public.assignments
    ADD COLUMN IF NOT EXISTS questions JSONB NOT NULL DEFAULT '[]'::jsonb;

-- 2. Mở rộng bảng submissions để lưu đáp án, điểm tự động và trạng thái/điểm vấn đáp
ALTER TABLE public.submissions
    ADD COLUMN IF NOT EXISTS quiz_answers JSONB NOT NULL DEFAULT '{}'::jsonb,
    ADD COLUMN IF NOT EXISTS auto_score NUMERIC(5,2) CHECK (auto_score IS NULL OR auto_score >= 0),
    ADD COLUMN IF NOT EXISTS submit_reason VARCHAR(30)
        CHECK (submit_reason IS NULL OR submit_reason IN ('manual', 'timeout', 'left_screen')),
    ADD COLUMN IF NOT EXISTS viva_completed BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS viva_completed_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS viva_score NUMERIC(5,2) CHECK (viva_score IS NULL OR viva_score >= 0),
    ADD COLUMN IF NOT EXISTS viva_ai_feedback TEXT;

-- 3. Tạo bảng viva_answers lưu chi tiết từng câu hỏi & câu trả lời vấn đáp của học sinh
CREATE TABLE IF NOT EXISTS public.viva_answers (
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

    CONSTRAINT uq_viva_submission_question UNIQUE (submission_id, question_number)
);

CREATE INDEX IF NOT EXISTS idx_viva_answers_submission_id
    ON public.viva_answers(submission_id);

DROP TRIGGER IF EXISTS trg_viva_answers_set_updated_at ON public.viva_answers;
CREATE TRIGGER trg_viva_answers_set_updated_at
    BEFORE UPDATE ON public.viva_answers
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- 4. Hàm helper RLS cho bảng viva_answers
CREATE OR REPLACE FUNCTION public.is_viva_submission_owner(p_submission_id UUID)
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

CREATE OR REPLACE FUNCTION public.is_viva_submission_lecturer(p_submission_id UUID)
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

-- 5. Cập nhật trigger bảo vệ trường chấm điểm trên submissions và viva_answers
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
            NEW.viva_score := NULL;
            NEW.viva_ai_feedback := NULL;
        ELSIF TG_OP = 'UPDATE' THEN
            NEW.score := OLD.score;
            NEW.feedback := OLD.feedback;
            NEW.viva_score := OLD.viva_score;
            NEW.viva_ai_feedback := OLD.viva_ai_feedback;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.guard_viva_answer_fields()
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

DROP TRIGGER IF EXISTS trg_viva_answers_guard_fields ON public.viva_answers;
CREATE TRIGGER trg_viva_answers_guard_fields
    BEFORE INSERT OR UPDATE ON public.viva_answers
    FOR EACH ROW EXECUTE FUNCTION public.guard_viva_answer_fields();

-- 6. RLS & Grants cho bảng viva_answers
ALTER TABLE public.viva_answers ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "viva_answers_select" ON public.viva_answers;
CREATE POLICY "viva_answers_select"
    ON public.viva_answers FOR SELECT TO authenticated
    USING (
        public.is_viva_submission_owner(submission_id)
        OR public.is_viva_submission_lecturer(submission_id)
    );

DROP POLICY IF EXISTS "viva_answers_insert" ON public.viva_answers;
CREATE POLICY "viva_answers_insert"
    ON public.viva_answers FOR INSERT TO authenticated
    WITH CHECK (
        public.is_viva_submission_owner(submission_id)
        OR public.is_viva_submission_lecturer(submission_id)
    );

DROP POLICY IF EXISTS "viva_answers_update" ON public.viva_answers;
CREATE POLICY "viva_answers_update"
    ON public.viva_answers FOR UPDATE TO authenticated
    USING (
        public.is_viva_submission_owner(submission_id)
        OR public.is_viva_submission_lecturer(submission_id)
    )
    WITH CHECK (
        public.is_viva_submission_owner(submission_id)
        OR public.is_viva_submission_lecturer(submission_id)
    );

DROP POLICY IF EXISTS "viva_answers_delete_lecturer" ON public.viva_answers;
CREATE POLICY "viva_answers_delete_lecturer"
    ON public.viva_answers FOR DELETE TO authenticated
    USING (public.is_viva_submission_lecturer(submission_id));

GRANT SELECT, INSERT, UPDATE, DELETE ON public.viva_answers TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_viva_submission_owner(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_viva_submission_lecturer(UUID) TO authenticated;
