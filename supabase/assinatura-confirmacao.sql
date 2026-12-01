-- =====================================================
-- ASSINATURA POR CONFIRMAÇÃO
-- Para quem não consegue desenhar a assinatura: o portal gera a assinatura
-- com o nome do colaborador e ele só confirma. Guarda também o local
-- (se o colaborador permitir) e o modo usado (nome ou desenho).
-- Rode uma vez no Supabase: SQL Editor → + → cole → Run (pode rodar de novo)
-- =====================================================
alter table public.confirmacoes add column if not exists local text;          -- localização do aparelho (se a pessoa permitir)
alter table public.confirmacoes add column if not exists modo text;           -- 'nome' (confirmou com o nome) ou 'desenho'
alter table public.assinaturas_holerite add column if not exists local text;
alter table public.assinaturas_holerite add column if not exists modo text;

drop function if exists public.confirmar_folha(text);
drop function if exists public.confirmar_folha(text, text, text);
create or replace function public.confirmar_folha(p_ref text, p_assinatura text default null, p_aparelho text default null,
  p_local text default null, p_modo text default null) returns timestamptz
language plpgsql security definer set search_path = public as $$
declare v_colab uuid; v_quando timestamptz;
begin
  v_colab := meu_colaborador();
  if v_colab is null then raise exception 'Conta sem cadastro de colaborador'; end if;
  if p_assinatura is not null and (p_assinatura not like 'data:image/png;base64,%' or length(p_assinatura) > 300000) then raise exception 'Assinatura inválida'; end if;
  insert into confirmacoes(colaborador_id, ref, assinatura, codigo, ip, aparelho, local, modo)
  values (v_colab, p_ref, p_assinatura, codigo_folha(v_colab, p_ref), ip_da_requisicao(), left(p_aparelho, 300), left(p_local, 200),
          case when p_modo in ('nome', 'desenho') then p_modo end)
  on conflict (colaborador_id, ref) do nothing;
  select confirmado_em into v_quando from confirmacoes where colaborador_id = v_colab and ref = p_ref;
  return v_quando;
end $$;

drop function if exists public.assinar_holerite(bigint, text, text);
create or replace function public.assinar_holerite(p_id bigint, p_assinatura text, p_aparelho text default null,
  p_local text default null, p_modo text default null) returns timestamptz
language plpgsql security definer set search_path = public as $$
declare v_colab uuid; v_ref text; v_quando timestamptz;
begin
  v_colab := meu_colaborador();
  if v_colab is null then raise exception 'Conta sem cadastro de colaborador'; end if;
  select ref into v_ref from holerites where id = p_id and colaborador_id = v_colab;
  if v_ref is null then raise exception 'Holerite não encontrado'; end if;
  if p_assinatura is null or p_assinatura not like 'data:image/png;base64,%' or length(p_assinatura) > 300000 then raise exception 'Assinatura inválida'; end if;
  insert into assinaturas_holerite(holerite_id, colaborador_id, assinatura, codigo, ip, aparelho, local, modo)
  values (p_id, v_colab, p_assinatura, codigo_holerite(p_id), ip_da_requisicao(), left(p_aparelho, 300), left(p_local, 200),
          case when p_modo in ('nome', 'desenho') then p_modo end)
  on conflict (holerite_id) do nothing;
  select assinado_em into v_quando from assinaturas_holerite where holerite_id = p_id;
  return v_quando;
end $$;

grant execute on function public.confirmar_folha(text, text, text, text, text) to authenticated;
grant execute on function public.assinar_holerite(bigint, text, text, text, text) to authenticated;
grant execute on function public.ip_da_requisicao() to authenticated;
