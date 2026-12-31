-- Each roast costs a Firecrawl scrape and an AI call, and the page needs no login.
-- This counts roasts per visitor and overall, and starts again each day (UTC).
CREATE TABLE public.roast_usage (
  day date NOT NULL DEFAULT current_date,
  visitor text NOT NULL, -- a keyed hash of the IP address, or 'everyone' for the overall count
  count integer NOT NULL DEFAULT 1,
  PRIMARY KEY (day, visitor)
);
ALTER TABLE public.roast_usage ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.roast_usage FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.roast_usage TO service_role;

-- Returns 'ok', 'visitor_limit' (10 a day each) or 'daily_limit' (200 a day in total)
CREATE FUNCTION public.take_roast(p_visitor text) RETURNS text
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
  v_count integer;
BEGIN
  IF p_visitor IS NOT NULL THEN
    INSERT INTO public.roast_usage AS u (visitor) VALUES (p_visitor)
    ON CONFLICT (day, visitor) DO UPDATE SET count = u.count + 1
    RETURNING u.count INTO v_count;
    IF v_count > 10 THEN RETURN 'visitor_limit'; END IF;
  END IF;

  INSERT INTO public.roast_usage AS u (visitor) VALUES ('everyone')
  ON CONFLICT (day, visitor) DO UPDATE SET count = u.count + 1
  RETURNING u.count INTO v_count;
  IF v_count = 1 THEN DELETE FROM public.roast_usage WHERE day < current_date; END IF;
  IF v_count > 200 THEN RETURN 'daily_limit'; END IF;
  RETURN 'ok';
END;
$$;
REVOKE EXECUTE ON FUNCTION public.take_roast(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.take_roast(text) TO service_role;
