--B样条插点
CREATE 
	OR REPLACE FUNCTION BSplineSmooth (line_geom geometry, mesh text,pt_num int4 ) RETURNS geometry AS $$ DECLARE

	line_geom_gkr geometry;
	p0 geometry;
	p1 geometry;
	p2 geometry;
	p3 geometry;
	
	u float := 0.0;
	
	array_geom geometry[];
	pt geometry;
	
	res_geom geometry;
	
	pro float := 0.0;
	
BEGIN 	

	--如果线段不合法返回空
	IF st_npoints(line_geom) < 2  THEN
		RETURN NULL;
	END IF;

	--给几何赋坐标系4326,如果不是84坐标系转平面为空
	line_geom := st_setsrid(line_geom, 4326);
	
	--先将84坐标转平面
	line_geom_gkr := WGS842GKR(line_geom,mesh::int8);
	
	--加入起点
	array_geom := array_append(array_geom, ST_StartPoint(line_geom_gkr));
	
	for j in 0 .. 7 loop
		
		pro := j::float/10::float;
		
		--从线段上取4个点
		p0 := ST_LineInterpolatePoint(line_geom_gkr,pro); 
		p1 := ST_LineInterpolatePoint(line_geom_gkr,pro+0.1); 
		p2 := ST_LineInterpolatePoint(line_geom_gkr,pro+0.2);  
		p3 := ST_LineInterpolatePoint(line_geom_gkr,pro+0.3); 
		
		FOR i IN 0..pt_num LOOP
			u := i::float/pt_num::float;
			pt := BSplineInterpolate(u,p0,p1,p2,p3);
			array_geom := array_append(array_geom, pt); 	
		END LOOP;
	
	END LOOP;
	
	--加入终点
	array_geom := array_append(array_geom, ST_EndPoint(line_geom_gkr));
	
	--构建曲线
	res_geom := st_makeline(array_geom);
	
	--坐标转换
	res_geom := GKR2WGS84(res_geom,mesh::int8);
	
	RETURN res_geom;

END;
$$ LANGUAGE plpgsql;


--贝塞尔插点
CREATE 
	OR REPLACE FUNCTION BezierSmooth (line_geom geometry, mesh text,pt_num int4 ) RETURNS geometry AS $$ DECLARE


	line_geom_gkr geometry;
	p0 geometry;
	p1 geometry;
	p2 geometry;
	p3 geometry;
	
	u float := 0.0;
	
	array_geom geometry[];
	pt geometry;
	
	res_geom geometry;
	
	pro float := 0.0;
	
BEGIN 	

	--如果线段不合法返回空
	IF st_npoints(line_geom) < 2  THEN
		RETURN NULL;
	END IF;

	--给几何赋坐标系4326,如果不是84坐标系转平面为空
	line_geom := st_setsrid(line_geom, 4326);
	
	--先将84坐标转平面
	line_geom_gkr := WGS842GKR(line_geom,mesh::int8);
	
	--加入起点
	array_geom := array_append(array_geom, ST_StartPoint(line_geom_gkr));
	
	for j in 0 .. 7 loop
		
		pro := j::float/10::float;
		
		--从线段上取4个点
		p0 := ST_LineInterpolatePoint(line_geom_gkr,pro); 
		p1 := ST_LineInterpolatePoint(line_geom_gkr,pro+0.1); 
		p2 := ST_LineInterpolatePoint(line_geom_gkr,pro+0.2);  
		p3 := ST_LineInterpolatePoint(line_geom_gkr,pro+0.3); 
		
		FOR i IN 0..pt_num LOOP
			u := i::float/pt_num::float;
			pt := BezierInterpolate(u,p0,p1,p2,p3);
			array_geom := array_append(array_geom, pt); 	
		END LOOP;
	
	END LOOP;
	
	--加入终点
	array_geom := array_append(array_geom, ST_EndPoint(line_geom_gkr));
	
	--构建曲线
	res_geom := st_makeline(array_geom);
	
	--坐标转换
	res_geom := GKR2WGS84(res_geom,mesh::int8);
	
	RETURN res_geom;

END;
$$ LANGUAGE plpgsql;



--Catmull-Rom样条
CREATE 
	OR REPLACE FUNCTION CatmullRomSmooth (line_geom geometry, mesh text,pt_num int4 ) RETURNS geometry AS $$ DECLARE

	line_geom_gkr geometry;
	p0 geometry;
	p1 geometry;
	p2 geometry;
	p3 geometry;
	
	u float := 0.0;
	
	array_geom geometry[];
	pt geometry;
	
	res_geom geometry;
	
	pro float := 0.0;
	
BEGIN 	

	--如果线段不合法返回空
	IF st_npoints(line_geom) < 2  THEN
		RETURN NULL;
	END IF;

	--给几何赋坐标系4326,如果不是84坐标系转平面为空
	line_geom := st_setsrid(line_geom, 4326);
	
	--先将84坐标转平面
	line_geom_gkr := WGS842GKR(line_geom,mesh::int8);
	
	--加入起点
	array_geom := array_append(array_geom, ST_StartPoint(line_geom_gkr));
	
	for j in 0 .. 7 loop
		
		pro := j::float/10::float;
		
		--从线段上取4个点
		p0 := ST_LineInterpolatePoint(line_geom_gkr,pro); 
		p1 := ST_LineInterpolatePoint(line_geom_gkr,pro+0.1); 
		p2 := ST_LineInterpolatePoint(line_geom_gkr,pro+0.2);  
		p3 := ST_LineInterpolatePoint(line_geom_gkr,pro+0.3); 
		
		FOR i IN 0..pt_num LOOP
			u := i::float/pt_num::float;
			pt := CatmullRomInterpolate(u,p0,p1,p2,p3);
			array_geom := array_append(array_geom, pt); 	
		END LOOP;
	
	END LOOP;
	
	--加入终点
	array_geom := array_append(array_geom, ST_EndPoint(line_geom_gkr));
	
	--构建曲线
	res_geom := st_makeline(array_geom);
	
	--坐标转换
	res_geom := GKR2WGS84(res_geom,mesh::int8);
	
	RETURN res_geom;

END;
$$ LANGUAGE plpgsql;



--B样条插点
CREATE 
	OR REPLACE FUNCTION BSplineInterpolate ( u float, p0 geometry,p1 geometry,p2 geometry,p3 geometry) RETURNS geometry AS $$ DECLARE

	
	pt geometry;
	
	u2 float := u*u;
	u3 float := u*u*u;
	
	pu3 geometry;
	pu2 geometry;
	pu1 geometry;	
	
BEGIN 	

	
	pu3 := ST_MakePoint(u3*((-1) * st_x(P0) + 3 * st_x(P1) - 3 * st_x(P2) + st_x(P3)) / 6, u3*((-1) * st_y(P0) + 3 * st_y(P1) - 3 * st_y(P2) + st_y(P3)) / 6,u3*((-1) * st_z(P0) + 3 * st_z(P1) - 3 * st_z(P2) + st_z(P3)) / 6);
	
	pu2 := ST_MakePoint(st_x(pu3)+(u2*(3*st_x(P0) - 6 * st_x(P1)+ 3 * st_x(P2)) / 6), st_y(pu3)+(u2*(3*st_y(P0) - 6 * st_y(P1)+ 3 * st_y(P2)) / 6),st_z(pu3)+(u2*(3*st_z(P0) - 6 * st_z(P1)+ 3 * st_z(P2)) / 6));
	
	pu1 := ST_MakePoint(st_x(pu2) + (u*((-3) * st_x(P0) + 3 * st_x(P2)) / 6),st_y(pu2) + (u*((-3) * st_y(P0) + 3 * st_y(P2)) / 6),st_z(pu2) + (u*((-3) * st_z(P0) + 3 * st_z(P2)) / 6));
	
	pt := ST_MakePoint(st_x(pu1) + ((st_x(P0)+4*st_x(P1)+st_x(P2)) / 6),st_y(pu1) + ((st_y(P0)+4*st_y(P1)+st_y(P2)) / 6),st_z(pu1) + ((st_z(P0)+4*st_z(P1)+st_z(P2)) / 6));
	
	
	return pt;

END;
$$ LANGUAGE plpgsql;


--贝塞尔插点
CREATE 
	OR REPLACE FUNCTION BezierInterpolate ( u float, p0 geometry,p1 geometry,p2 geometry,p3 geometry) RETURNS geometry AS $$ DECLARE

	
	pt geometry;
	
	u2 float := u*u;
	u3 float := u*u*u;
	
	pu3 geometry;
	pu2 geometry;
	pu1 geometry;	
	
BEGIN 	

	
	pu3 := ST_MakePoint(u3*((-1) * st_x(P0) + 3 * st_x(P1) - 3 * st_x(P2) + st_x(P3)), u3*((-1) * st_y(P0) + 3 * st_y(P1) - 3 * st_y(P2) + st_y(P3)),u3*((-1) * st_z(P0) + 3 * st_z(P1) - 3 * st_z(P2) + st_z(P3)));
	
	pu2 := ST_MakePoint(st_x(pu3)+(u2*(3*st_x(P0) - 6 * st_x(P1)+ 3 * st_x(P2))), st_y(pu3)+(u2*(3*st_y(P0) - 6 * st_y(P1)+ 3 * st_y(P2))),st_z(pu3)+(u2*(3*st_z(P0) - 6 * st_z(P1)+ 3 * st_z(P2))));
	
	pu1 := ST_MakePoint(st_x(pu2) + (u*((-3) * st_x(P0) + 3 * st_x(P1))),st_y(pu2) + (u*((-3) * st_y(P0) + 3 * st_y(P1))),st_z(pu2) + (u*((-3) * st_z(P0) + 3 * st_z(P1))));
	
	pt := ST_MakePoint(st_x(pu1) + st_x(P0),st_y(pu1) + st_y(P0),st_z(pu1) + st_z(P0));
	
	
	return pt;

END;
$$ LANGUAGE plpgsql;

--Catmull-Rom样条
CREATE 
	OR REPLACE FUNCTION CatmullRomInterpolate ( u float, p0 geometry,p1 geometry,p2 geometry,p3 geometry) RETURNS geometry AS $$ DECLARE

	
	pt geometry;
	
	u2 float := u*u;
	u3 float := u*u*u;
	
	pu3 geometry;
	pu2 geometry;
	pu1 geometry;	
	
BEGIN 	

	
	pu3 := ST_MakePoint(u3*((-1) * st_x(P0) + 3 * st_x(P1) - 3 * st_x(P2) + st_x(P3)) / 2, u3*((-1) * st_y(P0) + 3 * st_y(P1) - 3 * st_y(P2) + st_y(P3)) / 2,u3*((-1) * st_z(P0) + 3 * st_z(P1) - 3 * st_z(P2) + st_z(P3)) / 2);
	
	pu2 := ST_MakePoint(st_x(pu3)+(u2*(2*st_x(P0) - 5 * st_x(P1)+ 4 * st_x(P2)-st_x(p3)) / 2), st_y(pu3)+(u2*(2*st_y(P0) - 5 * st_y(P1)+ 4 * st_y(P2) -st_y(p3)) / 2),st_z(pu3)+(u2*(2*st_z(P0) - 5 * st_z(P1)+ 4 * st_z(P2)-st_z(p3)) / 2));
	
	pu1 := ST_MakePoint(st_x(pu2) + (u*((-1) * st_x(P0) + st_x(P2)) / 2),st_y(pu2) + (u*((-1) * st_y(P0) +  st_y(P2)) / 2),st_z(pu2) + (u*((-1) * st_z(P0) + st_z(P2)) / 2));
	
	pt := ST_MakePoint(st_x(pu1) + st_x(P1),st_y(pu1) + st_y(P1),st_z(pu1) + st_z(P1));
	
	
	return pt;

END;
$$ LANGUAGE plpgsql;


