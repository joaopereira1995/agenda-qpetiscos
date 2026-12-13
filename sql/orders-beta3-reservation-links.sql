-- Reservation lineage for a combined occupancy. Historic links are retained after release.
begin;
create table qp_orders_private.occupancy_reservations(
 user_id uuid not null,occupancy_id uuid not null,event_id uuid not null,primary key(user_id,occupancy_id,event_id)
);
alter table qp_orders_private.occupancy_reservations enable row level security;
revoke all on qp_orders_private.occupancy_reservations from public,anon,authenticated;
create function qp_orders_private.guard_linked_reservation() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if exists(select 1 from qp_orders_private.occupancy_reservations r join public.table_occupancy t on t.id=r.occupancy_id and t.user_id=r.user_id where r.user_id=old.user_id and r.event_id=old.id and t.released_at is null and t.invalidated_at is null) then
 if tg_op='DELETE' then raise exception 'QP_RELEASE_BEFORE_REASSIGN' using errcode='23514';end if;
 if new.table_group_id is distinct from old.table_group_id or new.completed is distinct from old.completed or new.deleted_at is distinct from old.deleted_at or new.event_date is distinct from old.event_date or new.event_time is distinct from old.event_time or new.type is distinct from old.type then raise exception 'QP_RELEASE_BEFORE_REASSIGN' using errcode='23514';end if;
 end if;
 if tg_op='DELETE' then return old;end if;return new;
end $$;
revoke all on function qp_orders_private.guard_linked_reservation() from public,anon,authenticated;
create trigger qp_guard_combined_reservation before update or delete on public.events for each row execute function qp_orders_private.guard_linked_reservation();
commit;
