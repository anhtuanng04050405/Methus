-- ============================================================================
-- MIGRATION V6: Chuyển `public.submissions.quiz_answers` sang mảng JSONB có thứ tự
--               theo đúng `questionNumbers` và gộp luôn Trắc nghiệm + Đúng/Sai
--               vào chung trường `answer`:
--   [
--     { "question": 32, "answer": "C" },
--     { "question": 26, "answer": null },
--     { "question": 23, "answer": { "A": true, "B": false, "C": true, "D": false } }
--   ]
-- Lý do dùng mảng JSONB thay vì object JSONB:
--   - PostgreSQL JSONB luôn tự sắp xếp lại key của object theo độ dài + bảng chữ cái,
--     còn mảng JSONB bảo toàn tuyệt đối thứ tự câu hỏi (32, 26, 9, ...).
--   - Không cần lưu riêng `questionNumbers` và `trueFalseAnswers`.
-- Chạy script này trong Supabase Dashboard -> SQL Editor -> New Query -> Run.
-- ============================================================================

CREATE OR REPLACE FUNCTION pg_temp.convert_quiz_answers_to_ordered_array(qa JSONB)
RETURNS JSONB
LANGUAGE plpgsql
AS $$
DECLARE
    result JSONB := '[]'::jsonb;
    ans_map JSONB;
    tf_map JSONB;
    q_nums JSONB;
    rec RECORD;
    val JSONB;
    seen_keys TEXT[] := ARRAY[]::TEXT[];
BEGIN
    IF qa IS NULL THEN
        RETURN '[]'::jsonb;
    END IF;

    -- Đã ở dạng mảng JSONB mới -> giữ nguyên
    IF jsonb_typeof(qa) = 'array' THEN
        RETURN qa;
    END IF;

    IF jsonb_typeof(qa) <> 'object' THEN
        RETURN '[]'::jsonb;
    END IF;

    ans_map := CASE
        WHEN jsonb_typeof(qa->'answers') = 'object' THEN qa->'answers'
        ELSE '{}'::jsonb
    END;
    tf_map := CASE
        WHEN jsonb_typeof(qa->'trueFalseAnswers') = 'object' THEN qa->'trueFalseAnswers'
        ELSE '{}'::jsonb
    END;
    q_nums := CASE
        WHEN jsonb_typeof(qa->'questionNumbers') = 'array' THEN qa->'questionNumbers'
        ELSE '[]'::jsonb
    END;

    -- 1. Duyệt đúng thứ tự trong questionNumbers (32, 26, 9, ...)
    IF jsonb_array_length(q_nums) > 0 THEN
        FOR rec IN
            SELECT elem AS q_text, ord
            FROM jsonb_array_elements_text(q_nums) WITH ORDINALITY AS t(elem, ord)
            ORDER BY ord
        LOOP
            IF rec.q_text ~ '^[0-9]+$' AND NOT (rec.q_text = ANY(seen_keys)) THEN
                seen_keys := array_append(seen_keys, rec.q_text);
                IF tf_map ? rec.q_text THEN
                    val := tf_map->rec.q_text;
                ELSIF ans_map ? rec.q_text THEN
                    val := ans_map->rec.q_text;
                ELSE
                    val := 'null'::jsonb;
                END IF;
                result := result || jsonb_build_array(
                    jsonb_build_object(
                        'question', rec.q_text::INT,
                        'answer', val
                    )
                );
            END IF;
        END LOOP;
    END IF;

    -- 2. Bổ sung các câu có trong answers/trueFalseAnswers nhưng chưa nằm trong questionNumbers
    FOR rec IN
        SELECT k AS q_text
        FROM (
            SELECT key AS k FROM jsonb_object_keys(ans_map) AS key
            UNION
            SELECT key AS k FROM jsonb_object_keys(tf_map) AS key
        ) u
        WHERE k ~ '^[0-9]+$'
          AND NOT (k = ANY(seen_keys))
        ORDER BY k::INT ASC
    LOOP
        seen_keys := array_append(seen_keys, rec.q_text);
        IF tf_map ? rec.q_text THEN
            val := tf_map->rec.q_text;
        ELSIF ans_map ? rec.q_text THEN
            val := ans_map->rec.q_text;
        ELSE
            val := 'null'::jsonb;
        END IF;
        result := result || jsonb_build_array(
            jsonb_build_object(
                'question', rec.q_text::INT,
                'answer', val
            )
        );
    END LOOP;

    RETURN result;
END;
$$;

-- 1. Đổi DEFAULT của `submissions.quiz_answers` sang mảng JSONB rỗng '[]'
ALTER TABLE public.submissions
    ALTER COLUMN quiz_answers SET DEFAULT '[]'::jsonb;

-- 2. Chuyển đổi toàn bộ dữ liệu `quiz_answers` dạng object cũ sang mảng JSONB đúng thứ tự
UPDATE public.submissions
SET quiz_answers = pg_temp.convert_quiz_answers_to_ordered_array(quiz_answers)
WHERE quiz_answers IS NULL
   OR jsonb_typeof(quiz_answers) <> 'array';

-- 3. Kiểm tra nhanh kết quả sau migration
SELECT
    id,
    quiz_answers,
    auto_score,
    submit_reason
FROM public.submissions
ORDER BY submitted_at DESC
LIMIT 5;
