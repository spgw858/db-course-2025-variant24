-- миграция (пункт 4): подготовка схемы к автоматическому распознаванию номеров (anpr)

-- 1. нормализованный столбец номера (верхний регистр без пробелов/дефисов) и индекс
alter table cars
    add column normalized_plate varchar(15)
    generated always as (upper(regexp_replace(plate_number, '[^а-яА-Яa-zA-Z0-9]', '', 'g'))) stored;

create unique index idx_cars_normalized_plate on cars(normalized_plate);

-- 2. таблица сырых событий с камер распознавания (камеры на въезде и выезде)
create table anpr_camera_logs (
    log_id bigint generated always as identity primary key,
    parking_id integer not null references parkings(parking_id) on delete cascade,
    camera_direction varchar(10) not null check (camera_direction in ('entry', 'exit')),
    recognized_plate varchar(15) not null,
    confidence numeric(5, 2) not null check (confidence between 0 and 100),
    photo_url text,
    captured_at timestamp not null default current_timestamp,
    matched_car_id integer references cars(car_id) on delete set null
);

create index idx_anpr_logs_plate_time on anpr_camera_logs(recognized_plate, captured_at desc);

-- 3. добавление признака автоматического въезда/выезда в сессии
alter table parking_sessions
    add column entry_source varchar(20) not null default 'operator' check (entry_source in ('operator', 'anpr')),
    add column exit_source varchar(20) check (exit_source in ('operator', 'anpr'));

/*
diff «было -> стало»:
1. было: поиск машины выполнялся по `cars.plate_number` без очистки пробелов и учёта регистра.
   стало: добавлен вычисляемый столбец `normalized_plate` с уникальным индексом `idx_cars_normalized_plate` для мгновенного сопоставления строки от камеры с записью автомобиля.
2. было: фиксация въезда/выезда велась только вручную оператором в `parking_sessions`.
   стало: добавлена таблица `anpr_camera_logs` (журнал кадров с камер с уровнем уверенности `confidence` и ссылкой на фото) и поля `entry_source`/`exit_source` в `parking_sessions` для разделения ручных и автоматических проездов.
*/
