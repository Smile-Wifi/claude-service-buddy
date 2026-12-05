-- Optional demo services so the customer app is not empty. Run after schema.sql.
with s(biz, name, cat, rate) as (values
  ('Maria''s Cleaners','Home deep cleaning','House Cleaning',350),
  ('CoolFix PH','Aircon cleaning','Aircon Technician',500),
  ('Juan Plumbing','Pipe leak repair','Plumber',400),
  ('BrightSpark','Wiring and outlets','Electrician',450),
  ('ColorPro','Interior painting','Painter',380),
  ('Lipat Bahay','Light moving','Mover',600),
  ('Kap Carpentry','Cabinet and door repair','Carpenter',420),
  ('Gupit Mobile','Home haircut','Barber',300),
  ('Relax Home','Hilot massage','Massage Therapist',420),
  ('Fix-It Appliance','Washing machine repair','Appliance Repair',450),
  ('Green Thumb','Garden clean-up','Gardener',350),
  ('Lens and Co','Event photographer','Photographer',800)),
m as (insert into public.merchants(biz) select distinct biz from s returning id, biz)
insert into public.services(merchant_id, name, category, rate)
select m.id, s.name, s.cat, s.rate from s join m on m.biz = s.biz;
