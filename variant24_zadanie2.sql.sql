-- полная схема бд «платная парковка» (12 таблиц)

-- 1. парковки
create table parkings (
    parking_id integer generated always as identity primary key,
    name varchar(100) not null,
    address varchar(255) not null,
    total_spots integer not null check (total_spots > 0)
);

-- 2. парковочные места
create table spots (
    spot_id integer generated always as identity primary key,
    parking_id integer not null references parkings(parking_id) on delete cascade,
    spot_number varchar(10) not null,
    is_occupied boolean not null default false,
    unique (parking_id, spot_number)
);

-- 3. тарифы (почасовые / дневные)
create table tariffs (
    tariff_id integer generated always as identity primary key,
    parking_id integer not null references parkings(parking_id) on delete cascade,
    tariff_type varchar(20) not null check (tariff_type in ('hourly', 'daily')),
    price numeric(10, 2) not null check (price >= 0),
    is_active boolean not null default true
);

-- 4. клиенты
create table clients (
    client_id integer generated always as identity primary key,
    full_name varchar(150) not null,
    phone varchar(20) not null unique,
    email varchar(100)
);

-- 5. автомобили
create table cars (
    car_id integer generated always as identity primary key,
    client_id integer not null references clients(client_id) on delete restrict,
    plate_number varchar(15) not null unique,
    brand_model varchar(100)
);

-- 6. операторы
create table operators (
    operator_id integer generated always as identity primary key,
    full_name varchar(150) not null,
    tab_number varchar(20) not null unique
);

-- 7. смены операторов
create table shifts (
    shift_id integer generated always as identity primary key,
    operator_id integer not null references operators(operator_id) on delete restrict,
    parking_id integer not null references parkings(parking_id) on delete restrict,
    started_at timestamp not null,
    ended_at timestamp,
    check (ended_at is null or ended_at >= started_at)
);

-- 8. абонементы
create table subscriptions (
    subscription_id integer generated always as identity primary key,
    car_id integer not null references cars(car_id) on delete cascade,
    parking_id integer not null references parkings(parking_id) on delete cascade,
    valid_from date not null,
    valid_to date not null,
    price numeric(10, 2) not null check (price >= 0),
    check (valid_to >= valid_from)
);

-- 9. сессии парковки
create table parking_sessions (
    session_id bigint generated always as identity primary key,
    car_id integer not null references cars(car_id) on delete restrict,
    spot_id integer not null references spots(spot_id) on delete restrict,
    tariff_id integer not null references tariffs(tariff_id) on delete restrict,
    shift_id integer not null references shifts(shift_id) on delete restrict,
    entry_time timestamp not null,
    exit_time timestamp,
    calculated_cost numeric(10, 2) not null default 0.00 check (calculated_cost >= 0),
    status varchar(20) not null default 'active' check (status in ('active', 'completed')),
    check (exit_time is null or exit_time >= entry_time)
);

-- 10. оплаты
create table payments (
    payment_id bigint generated always as identity primary key,
    session_id bigint references parking_sessions(session_id) on delete restrict,
    subscription_id integer references subscriptions(subscription_id) on delete restrict,
    amount numeric(10, 2) not null check (amount >= 0),
    payment_method varchar(20) not null check (payment_method in ('card', 'cash', 'sbp')),
    paid_at timestamp not null default current_timestamp,
    check (session_id is not null or subscription_id is not null)
);

-- 11. штрафы
create table fines (
    fine_id bigint generated always as identity primary key,
    session_id bigint references parking_sessions(session_id) on delete set null,
    car_id integer not null references cars(car_id) on delete restrict,
    reason varchar(200) not null,
    amount numeric(10, 2) not null check (amount > 0),
    is_paid boolean not null default false,
    issued_at timestamp not null default current_timestamp
);

-- 12. инциденты
create table incidents (
    incident_id bigint generated always as identity primary key,
    parking_id integer not null references parkings(parking_id) on delete restrict,
    session_id bigint references parking_sessions(session_id) on delete set null,
    operator_id integer not null references operators(operator_id) on delete restrict,
    description text not null,
    occurred_at timestamp not null default current_timestamp
);

-- индексы для внешних ключей и частых выборок
create index idx_spots_parking on spots(parking_id);
create index idx_cars_client on cars(client_id);
create index idx_sessions_car on parking_sessions(car_id);
create index idx_sessions_entry on parking_sessions(entry_time);
create index idx_subscriptions_car_dates on subscriptions(car_id, parking_id, valid_from, valid_to);

-- тестовые данные
insert into parkings (name, address, total_spots) values
('центральная', 'ул. ленина, 45', 50),
('вокзальная', 'пл. привокзальная, 1', 80);

insert into spots (parking_id, spot_number) values
(1, 'A-01'), (1, 'A-02'), (1, 'A-03'), (2, 'B-01'), (2, 'B-02');

insert into tariffs (parking_id, tariff_type, price) values
(1, 'hourly', 100.00), (1, 'daily', 800.00), (2, 'hourly', 80.00);

insert into clients (full_name, phone, email) values
('иванов иван иванович', '+79021112233', 'ivanov@mail.ru'),
('петрова анна сергеевна', '+79024445566', 'petrova@mail.ru');

insert into cars (client_id, plate_number, brand_model) values
(1, 'А123ВС59', 'kia rio'),
(2, 'Е777КХ59', 'toyota camry');

insert into operators (full_name, tab_number) values
('сидоров алексей петрович', 'OP-01');

insert into shifts (operator_id, parking_id, started_at) values
(1, 1, '2026-12-25 08:00:00');

insert into subscriptions (car_id, parking_id, valid_from, valid_to, price) values
(2, 1, '2026-12-01', '2026-12-31', 5000.00);

insert into parking_sessions (car_id, spot_id, tariff_id, shift_id, entry_time) values
(1, 1, 1, 1, '2026-12-25 09:15:00'),
(2, 2, 1, 1, '2026-12-25 10:00:00');
