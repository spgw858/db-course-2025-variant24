-- 1. триггер: при выезде считать стоимость по тарифу, если нет активного абонемента
create or replace function fn_calc_parking_cost()
returns trigger as $$
declare
    v_parking_id integer;
    v_has_sub boolean;
    v_tariff_type varchar(20);
    v_price numeric(10, 2);
    v_hours numeric;
    v_days numeric;
begin
    if new.exit_time is not null and (old.exit_time is null or new.exit_time <> old.exit_time) then
        select parking_id into v_parking_id from spots where spot_id = new.spot_id;

        select exists(
            select 1 from subscriptions
            where car_id = new.car_id
              and parking_id = v_parking_id
              and new.exit_time::date between valid_from and valid_to
        ) into v_has_sub;

        if v_has_sub then
            new.calculated_cost := 0.00;
        else
            select tariff_type, price into v_tariff_type, v_price
            from tariffs where tariff_id = new.tariff_id;

            if v_tariff_type = 'hourly' then
                v_hours := greatest(1, ceil(extract(epoch from (new.exit_time - new.entry_time)) / 3600.0));
                new.calculated_cost := v_hours * v_price;
            else
                v_days := greatest(1, ceil(extract(epoch from (new.exit_time - new.entry_time)) / 86400.0));
                new.calculated_cost := v_days * v_price;
            end if;
        end if;

        new.status := 'completed';
        update spots set is_occupied = false where spot_id = new.spot_id;
    end if;

    return new;
end;
$$ language plpgsql;

create trigger trg_calc_parking_cost
before update on parking_sessions
for each row
execute function fn_calc_parking_cost();

-- 2. отчёт: загрузка парковочных мест по часам суток
create or replace view v_hourly_spots_load as
with hours as (
    select generate_series(0, 23) as hour_num
)
select
    p.name as parking_name,
    h.hour_num as hour_of_day,
    count(ps.session_id) as occupied_spots_count,
    p.total_spots,
    round(count(ps.session_id)::numeric / p.total_spots * 100, 2) as load_percent
from parkings p
cross join hours h
left join spots s on s.parking_id = p.parking_id
left join parking_sessions ps on ps.spot_id = s.spot_id
    and extract(hour from ps.entry_time) <= h.hour_num
    and (ps.exit_time is null or extract(hour from ps.exit_time) >= h.hour_num)
group by p.parking_id, p.name, p.total_spots, h.hour_num
order by p.name, h.hour_num;

-- 3. приватность: оператор не видит фио и email клиента — только номер машины и статус места
create or replace view v_operator_active_sessions as
select
    ps.session_id,
    p.name as parking_name,
    s.spot_number,
    c.plate_number,
    c.brand_model,
    '*** скрыто ***'::varchar as client_full_name,
    ps.entry_time,
    ps.status
from parking_sessions ps
join cars c on c.car_id = ps.car_id
join spots s on s.spot_id = ps.spot_id
join parkings p on p.parking_id = s.parking_id;
