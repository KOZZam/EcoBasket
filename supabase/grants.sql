-- Run once if you set up the tables before 18 December 2026 (schema.sql
-- now includes this). Lets signed-in people use their own rows.
grant select, insert, update, delete on public.user_state to authenticated;
grant select, insert, update, delete on public.saved_carts to authenticated;
revoke all on public.user_state, public.saved_carts from anon;
