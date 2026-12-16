-- =====================================================
-- Colaborador desligado perde o acesso ao portal
-- • Quando o RH marca "Desligado", o banco guarda o dia em que isso foi feito (desligado_em).
-- • O colaborador vê um aviso ao entrar e ainda usa o portal até o fim do dia
--   do desligamento (ou do dia em que o RH marcou, se for depois).
-- • A partir do dia seguinte, o banco não entrega mais nada a essa conta:
--   cadastro, ponto, holerites, assinaturas e avisos ficam fechados, mesmo pela API.
-- • O RH continua vendo todo o histórico do desligado.
-- Rode uma vez no Supabase: SQL Editor → + → cole → Run (pode rodar de novo sem problema)
-- =====================================================
alter table public.colaboradores add column if not exists desligado_em date;

-- Dia de hoje no horário de Brasília
create or replace function public.hoje_br() returns date
language sql stable as $$ select (now() at time zone 'America/Sao_Paulo')::date; $$;

-- Primeiro dia SEM acesso (null = acesso normal)
create or replace function public.fim_acesso(p_situacao text, p_demissao date, p_desligado_em date) returns date
language sql immutable as $$
  select case when p_situacao = 'Desligado' then greatest(p_demissao, p_desligado_em) + 1 end;
$$;

-- Guarda o dia em que o RH marcou o desligamento (e limpa se voltar para Ativo)
create or replace function public.marca_desligado_em() returns trigger
language plpgsql as $$
begin
  if new.situacao = 'Desligado' then
    if tg_op = 'INSERT' or old.situacao is distinct from 'Desligado' then new.desligado_em := public.hoje_br(); end if;
  else
    new.desligado_em := null;
  end if;
  return new;
end $$;
drop trigger if exists trg_desligado_em on public.colaboradores;
create trigger trg_desligado_em before insert or update of situacao on public.colaboradores
  for each row execute function public.marca_desligado_em();

-- O cadastro do próprio usuário só "existe" para ele enquanto o acesso estiver valendo.
-- Todas as permissões do colaborador (ponto, holerites, assinaturas) passam por aqui.
create or replace function public.meu_colaborador() returns uuid
language sql stable security definer set search_path = public as $$
  select id from colaboradores
   where user_id = auth.uid()
     and coalesce(fim_acesso(situacao, demissao, desligado_em) > hoje_br(), true);
$$;

drop policy if exists "colab: ver" on public.colaboradores;
create policy "colab: ver" on public.colaboradores for select to authenticated
  using (public.is_admin() or id = public.meu_colaborador());

drop policy if exists "avisos: ver" on public.avisos;
create policy "avisos: ver" on public.avisos for select to authenticated
  using (public.is_admin() or public.meu_colaborador() is not null);

-- Situação do acesso de quem está logado (usado na tela de login e no aviso)
create or replace function public.meu_acesso() returns json
language sql stable security definer set search_path = public as $$
  select json_build_object('situacao', situacao, 'demissao', demissao,
           'fim_acesso', fim_acesso(situacao, demissao, desligado_em),
           'encerrado', coalesce(fim_acesso(situacao, demissao, desligado_em) <= hoje_br(), false))
    from colaboradores where user_id = auth.uid();
$$;

-- Primeiro acesso: desligado com acesso encerrado não consegue criar a conta
create or replace function public.checar_codigo(p_cpf text, p_codigo text) returns text
language plpgsql security definer set search_path = public as $$
declare c colaboradores%rowtype;
begin
  select * into c from colaboradores where cpf = p_cpf;
  if not found or c.user_id is not null or c.codigo_acesso is null then return 'invalido'; end if;
  if c.tentativas >= 5 then return 'bloqueado'; end if;
  if c.codigo_acesso <> upper(trim(p_codigo)) then
    update colaboradores set tentativas = tentativas + 1 where id = c.id;
    return 'invalido';
  end if;
  if fim_acesso(c.situacao, c.demissao, c.desligado_em) <= hoje_br() then return 'encerrado'; end if;
  return 'ok';
end $$;

create or replace function public.vincular_conta(p_cpf text, p_codigo text) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  update colaboradores
     set user_id = auth.uid(), codigo_acesso = null, tentativas = 0
   where cpf = p_cpf and user_id is null and tentativas < 5
     and codigo_acesso = upper(trim(p_codigo))
     and coalesce(fim_acesso(situacao, demissao, desligado_em) > hoje_br(), true);
  return found;
end $$;

grant select (desligado_em) on public.colaboradores to authenticated;
revoke execute on function public.marca_desligado_em() from public, anon, authenticated;
revoke execute on function public.hoje_br(), public.fim_acesso(text, date, date), public.meu_acesso() from public, anon;
grant execute on function public.hoje_br(), public.fim_acesso(text, date, date), public.meu_acesso() to authenticated;
grant execute on function public.checar_codigo(text,text)  to anon, authenticated;
grant execute on function public.vincular_conta(text,text) to authenticated;
