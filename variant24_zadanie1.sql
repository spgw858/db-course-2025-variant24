-- нормализованная схема (3нф / bcnf) по исходной таблице заказчика

create table clients (
    client_id integer generated always as identity primary key,
    full_name varchar(150) not null,
    phone varchar(20) not null unique
);

create table cars (
    car_plate varchar(15) primary key,
    client_id integer not null references clients(client_id) on delete restrict
);

create table parkings (
    parking_id integer generated always as identity primary key,
    parking_name varchar(100) not null,
    address varchar(255) not null
);

create table spots (
    spot_id integer generated always as identity primary key,
    parking_id integer not null references parkings(parking_id) on delete cascade,
    spot_number varchar(10) not null,
    unique (parking_id, spot_number)
);

create table parking_sessions (
    session_id bigint generated always as identity primary key,
    car_plate varchar(15) not null references cars(car_plate) on delete restrict,
    spot_id integer not null references spots(spot_id) on delete restrict,
    entry_time timestamp not null,
    exit_time timestamp,
    cost numeric(10, 2) not null default 0.00 check (cost >= 0),
    check (exit_time is null or exit_time >= entry_time)
);
