DROP TABLE aa_Spiral_geom;

CREATE TABLE aa_Spiral_geom as
WITH tab as(
select geometry(m1.geometry) in_geom,geometry(m2.geometry) out_geom1,geometry(m3.geometry) out_geom2, '20168783' mesh from had_lane_mark_link m1,had_lane_mark_link m2,had_lane_mark_link m3 where m1.link_pid = 176698398991565135 AND m2.link_pid = 176698385074864605 AND m3.link_pid = 176698366498291979),
tmp as(select geometry(m1.geometry) in_geom,geometry(m2.geometry) out_geom1,geometry(m3.geometry) out_geom2, '20168783' mesh from had_lane_link m1,had_lane_link m2,had_lane_link m3 where m1.link_pid = 176698323905134920 AND m2.link_pid = 176698338467758401 AND m3.link_pid = 176698338467758403)
select 1::INT as id,CreateEulerSpiral(in_geom,out_geom1,mesh) as new_geom from tab  UNION ALL
select 2::INT as id,CreateEulerSpiral(in_geom,out_geom2,mesh) as new_geom from tab  UNION ALL
select 3::INT as id,CreateEulerSpiral(in_geom,out_geom1,mesh) as new_geom from tmp  UNION ALL
select 4::INT as id,CreateEulerSpiral(in_geom,out_geom2,mesh) as new_geom from tmp;

CREATE TABLE aa_Spiral_geom as
WITH tab as(
select geometry(m1.geometry) in_geom,geometry(m2.geometry) out_geom1,geometry(m3.geometry) out_geom2, '20168783' mesh from had_lane_mark_link m1,had_lane_mark_link m2,had_lane_mark_link m3 where m1.link_pid = 176698380503073046 AND m2.link_pid = 176698393564135821 AND m3.link_pid = 176698398991565135)
select 1::INT as id,CreateEulerSpiral(in_geom,out_geom1,mesh) as new_geom from tab  UNION ALL
select 2::INT as id,CreateEulerSpiral(out_geom2,out_geom1,mesh) as new_geom from tab
