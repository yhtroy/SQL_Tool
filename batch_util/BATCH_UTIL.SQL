--检查指定位是否为1
--i_num输入为十进制数
--i_bit为i_num转32位二进制后第几位的值。例如车道的第0位1位等
--返回值为0或者1。0标示该位没选中；1标示该位被选中
create or replace function check_32bit(i_num numeric,i_bit int) returns int as $$
declare
i_val int;
begin
	i_val := i_num;
	return substring(i_val::bit(32), 32-i_bit,1)::int; 
  
end;
$$ language plpgsql;

--根据输入的几何生成多点
--geo输入为以下几种几何：多点、点、线、面、多线、NULL
--返回值为多点。多点（原值返回）、点（返回多点）、线（取起点返回多点）、面（取第一个点返回多点）、多线（取第一个对象的第一个点返回多点）、NULL（返回为0的多点）
create or replace function create_multi_point(geo geometry) returns geometry as $$
declare

begin

  IF "public".GeometryType(GEO) = 'MULTIPOINT' THEN
		RETURN GEO;
	ELSEIF "public".GeometryType(GEO) = 'POINT' THEN
		RETURN "public".ST_Points(GEO);
	ELSEIF "public".GeometryType(GEO) = 'LINESTRING' THEN
		RETURN "public".ST_Points("public".ST_StartPoint(GEO));
	ELSEIF "public".GeometryType(GEO) = 'POLYGON' THEN
		RETURN "public".ST_Points("public".ST_StartPoint("public".st_exteriorring(GEO)));
	ELSEIF "public".GeometryType(GEO) = 'MULTILINESTRING' THEN
		RETURN "public".ST_Points("public".ST_StartPoint("public".ST_GeometryN(GEO, 1)));
  END IF;

	RETURN "public".ST_Points("public".ST_SetSRID("public".ST_MakePoint(0.0, 0.0,0.0),4326)); 
  
end;
$$ language plpgsql;

--删除指定的表
--v_name 需要删除的表名
create or replace PROCEDURE batch_drop_tab(v_name TEXT) as $$
declare
v_sql text;
begin

	--判断表是否存在
	IF to_regclass(v_name) is not null THEN
		v_sql := 'drop TABLE '|| v_name;
		EXECUTE v_sql;
	END IF;
  
end;
$$ language plpgsql;

--根据线段的百分比在线上加点
--V_GEOM 需要处理的几何（该几何是4维点M值存储了点的类型前期需要处理）
--V_PERCENT 加点的百分比
--V_TOLERANCE 插点阈值单位米
 create or replace  FUNCTION ST_SET_POINT_PERCENT(V_GEOM      IN GEOMETRY,
                                V_PERCENT   IN FLOAT,
                                V_TOLERANCE IN FLOAT DEFAULT 0.2) returns geometry_dump as
																$$
																
  declare      
  
    V_EXTEND      FLOAT := st_length(geography(V_GEOM)) * V_PERCENT;
    V_LENGTH      FLOAT := 0;
    V_LEN         FLOAT := 0;  
    V_S_PRO_LEN FLOAT := 0;
    V_E_PRO_LEN FLOAT := 0;	
		V_NEW_POINT geometry;
		var_point_num int;
		var_return_geo geometry_dump;
		Var_geom   geometry[] ;
		check_flag bool:=FALSE;
		s_m int;
		e_m int;

		
  BEGIN
  
		var_point_num := st_Numpoints(V_GEOM);
		
		if V_PERCENT = 0 then
			var_return_geo.path[1]:=1;
			var_return_geo.geom:=V_GEOM;			
    ELSIF ABS(st_length(geography(V_GEOM)) - V_EXTEND) <= V_TOLERANCE THEN
			var_return_geo.path[1]:=var_point_num;
			var_return_geo.geom:=V_GEOM;     
    
    ELSE
    
			
      FOR i IN 1.. var_point_num-1 LOOP	
	
			
				if check_flag then
				
					Var_geom := array_append(Var_geom,ST_PointN(V_GEOM,i+1));	
					continue;
					
				end if;
      
				
				
        V_LEN := ST_Distance ( geography ( ST_PointN(V_GEOM,i) ), geography ( ST_PointN(V_GEOM,i+1)) ) ;
				
        V_LENGTH      := V_LENGTH + V_LEN;
      
			--添加第一个点
			IF i = 1 THEN
			  Var_geom := array_append(Var_geom,ST_PointN(V_GEOM,i));
			END IF;
		
			--添加阈值解决投影点误差问题
			IF abs(V_EXTEND - V_LENGTH) <= V_TOLERANCE then
				Var_geom := array_append(Var_geom,ST_PointN(V_GEOM,i+1));
				var_return_geo.PATH [ 1 ]:= i + 1;
				check_flag := TRUE;
				continue;
			ELSEIF (V_EXTEND < V_LENGTH) THEN
        
          V_NEW_POINT   := ST_LineInterpolatePoint(V_GEOM,V_PERCENT);		
					
					--重新构造插入点的M值
					V_NEW_POINT := st_makepoint(st_x(V_NEW_POINT), st_y(V_NEW_POINT), st_z(V_NEW_POINT), 0);
        
          V_S_PRO_LEN := ST_Distance ( geography ( ST_PointN(V_GEOM,i) ), geography ( V_NEW_POINT) ) ;
          V_E_PRO_LEN := ST_Distance ( geography ( ST_PointN(V_GEOM,i+1) ), geography ( V_NEW_POINT) ) ;
					
					s_m := st_m(ST_PointN(V_GEOM,i));
					e_m := st_m(ST_PointN(V_GEOM,i+1));
        
          IF V_S_PRO_LEN > V_TOLERANCE AND V_E_PRO_LEN > V_TOLERANCE THEN
           
					Var_geom := array_append(Var_geom,v_new_point);					
				   
					var_return_geo.path[1]:=i+1;
					
					ELSIF V_S_PRO_LEN <= V_TOLERANCE and  V_E_PRO_LEN <= V_TOLERANCE THEN
						
					IF s_m >= e_m THEN
						var_return_geo.PATH [ 1 ]:= i;
					ELSE 
						var_return_geo.PATH [ 1 ]:= i + 1;							
					END IF;
          
          ELSIF V_S_PRO_LEN <= V_TOLERANCE THEN
					
            var_return_geo.path[1]:=i;
						
          ELSE
					
            var_return_geo.path[1]:=i+1;
          
          END IF;
       
					check_flag := TRUE;
					
        END IF;
				
				--添加最后一个点
				Var_geom := array_append(Var_geom,ST_PointN(V_GEOM,i+1));	
			
				
      END LOOP;
		
			--生成记录集			
			var_return_geo.geom:=ST_MakeLine(Var_geom); 
    
    END IF;		
		
  
	RETURN var_return_geo;
  
end;
$$ language plpgsql;

--基于两个索引点截取线段
 create or replace  FUNCTION ST_SPLIT_LINK_BY_OFFSET(S_OFFSET in int,
                        E_OFFSET in int,
                        LINK_GEO IN GEOMETRY)  returns geometry as $$
																
  declare    
    J       				int;
		var_point_num 	int;		
		Var_array_geom  geometry[] ;
  
  BEGIN
	
		var_point_num := st_Numpoints(LINK_GEO);
  
    IF LINK_GEO IS NULL OR S_OFFSET = E_OFFSET OR S_OFFSET < 1 OR
       E_OFFSET > var_point_num THEN
      RETURN NULL;
    END IF;
  
    J := 1;
    FOR I IN S_OFFSET .. E_OFFSET LOOP
		
			Var_array_geom[j] :=ST_PointN(LINK_GEO,i);
	
      J := J + 1;
    END LOOP;		
  
    RETURN ST_MakeLine(Var_array_geom);
  
end;
$$ language plpgsql;

--基于线的点索引构造PA几何
 create or replace FUNCTION st_create_multi_point_by_link(S_OFFSET in int,
                         E_OFFSET in int,
                         LINK_GEO IN GEOMETRY)   returns geometry as $$
																
  declare    
  
  BEGIN
  
    IF LINK_GEO IS NULL OR S_OFFSET < 1 OR
       E_OFFSET > st_Numpoints(LINK_GEO) THEN
      RETURN NULL;
    END IF;
  
    IF S_OFFSET = E_OFFSET THEN
    
      RETURN ST_Points(ST_PointN(LINK_GEO,S_OFFSET));
		
    ELSIF S_OFFSET < E_OFFSET THEN
		
			RETURN ST_Points(ST_MakeLine(ST_PointN(LINK_GEO,S_OFFSET),ST_PointN(LINK_GEO,E_OFFSET)));			
    
    END IF;
  
    RETURN NULL;
  
end;
$$ language plpgsql;


--将3维的线转成4维的线，4维点记录点的类型
--0 现状点
--1 节点
--2 图廓点
 create or replace  FUNCTION ST_3D_convert_4D(V_GEOM      IN GEOMETRY,
                                V_s_node   IN INT DEFAULT 1,
                                V_e_node IN INT DEFAULT 1) returns geometry as
																$$
																
  declare 
		var_point_num int;
		var_point geometry;
		Var_geom   geometry[] ;
		x float8;
		y float8;
		z float8;
		m float8;
		
  BEGIN
	
	var_point_num := st_Numpoints ( V_GEOM );
	
	FOR i IN 1..var_point_num
	LOOP
	
	var_point := ST_PointN ( V_GEOM, i);
	x:= st_x(var_point);
	y:=st_y(var_point);
	z:=st_z(var_point);
	
	IF i = 1 THEN
		M := V_s_node;		
	ELSEIF i = var_point_num THEN
		M := V_e_node;
	ELSE 
		M := 0;			
	END IF;
	
--添加点
	Var_geom := array_append( Var_geom, st_makepoint(x, y, z, m));
		
	END LOOP;
	
--生成4维的线
 RETURN ST_MakeLine ( Var_geom );
				
	end;
$$ language plpgsql;

--将4维的线转成3维的线
CREATE 
	OR REPLACE FUNCTION ST_4D_convert_3D ( V_GEOM IN GEOMETRY ) RETURNS geometry AS $$ DECLARE
	var_point_num INT;
var_point geometry;
Var_geom geometry [] ;
x float8;
y float8;
z float8;
BEGIN
		var_point_num := st_Numpoints ( V_GEOM );
	FOR i IN 1..var_point_num
	LOOP
	var_point := ST_PointN ( V_GEOM, i );
	x := st_x ( var_point );
	y := st_y ( var_point );
	z := st_z ( var_point );
--添加点
	Var_geom := array_append( Var_geom, st_makepoint ( x, y, z ) );
	
END LOOP;
--生成4维的线
RETURN ST_MakeLine ( Var_geom );

END;
$$ LANGUAGE plpgsql;


--根据线段的点生成指定长度的垂线
--V_GEOM 需要生成垂线的几何
--V_distance 垂线的长度
--V_flag 基于形状点扩展垂线的状态 0 左右两边同时扩展 1 右边扩展 -1 左边扩展 
--select link_pid,g.path[1] id,g.geom from had_link,ST_line_point_vertical(geometry,10,-1) g 
CREATE 
	OR REPLACE FUNCTION ST_line_point_vertical ( V_GEOM IN GEOMETRY, V_distance IN FLOAT, V_flag IN FLOAT DEFAULT 0 ) RETURNS SETOF geometry_dump AS $$ DECLARE
	s_point geometry;
	e_point geometry;
	s_vertical_point geometry;
	e_vertical_point geometry;
	line_geo geometry;
	ang float8;
	point_num INT;
	dump_geo geometry_dump;
BEGIN


	--获取点数
	point_num := st_Numpoints ( V_GEOM );
	
	FOR i IN 1..point_num - 1	LOOP
		--取第一个点
		s_point := ST_PointN ( V_GEOM, i );
		--取第二个点
		e_point := ST_PointN ( V_GEOM, i + 1 );
		
		IF i = 1 THEN
			--计算第一个点与正北的夹角
			ang := degrees( st_azimuth ( e_point, s_point ) );
			--生成新的垂线


		IF v_flag = -1 THEN		
			s_vertical_point := s_point;
			e_vertical_point := geometry ( st_project ( geography ( s_point ), V_distance, radians( ang + 90 ) ) );
		--投影点是二维的转三维z值与e_point保持一致
			e_vertical_point := st_setsrid(st_makepoint(st_x(s_vertical_point), st_y(s_vertical_point), st_z(s_point)),4326) ;	

		elsif v_flag = 1 then
			s_vertical_point := s_point;
			e_vertical_point := geometry ( st_project ( geography ( s_point ), V_distance, radians( ang + 270 ) ) );
		--投影点是二维的转三维z值与e_point保持一致
			e_vertical_point := st_setsrid(st_makepoint(st_x(e_vertical_point), st_y(e_vertical_point), st_z(s_point)),4326);		
			
		ELSE	
			s_vertical_point := geometry ( st_project ( geography ( s_point ), V_distance, radians( ang + 90 ) ) );
			e_vertical_point := geometry ( st_project ( geography ( s_point ), V_distance, radians( ang + 270 ) ) );
		--投影点是二维的转三维z值与e_point保持一致
			s_vertical_point := st_setsrid(st_makepoint(st_x(s_vertical_point), st_y(s_vertical_point), st_z(s_point)),4326);
			e_vertical_point := st_setsrid(st_makepoint(st_x(e_vertical_point), st_y(e_vertical_point), st_z(s_point)),4326);		
		
		END IF;
		
			line_geo:=st_makeline(s_vertical_point, e_vertical_point);

			dump_geo.PATH [ 1 ]:= i;
			dump_geo.geom := line_geo;
			
			return next dump_geo;
		
		END IF;
		
		--计算第二个点与正北的夹角		
		ang := degrees( st_azimuth ( s_point, e_point ) );
		
		--生成新的垂线
		IF	v_flag = - 1 THEN
			s_vertical_point := e_point;
			e_vertical_point := geometry ( st_project ( geography ( e_point ), V_distance, radians( ang + 90 ) ) );
			--投影点是二维的转三维z值与e_point保持一致
			e_vertical_point := st_setsrid(st_makepoint(st_x(s_vertical_point), st_y(s_vertical_point), st_z(e_point)),4326) ;		
		elsif v_flag = 1 THEN
			s_vertical_point := e_point;
			e_vertical_point := geometry ( st_project ( geography ( e_point ), V_distance, radians( ang + 270 ) ) );
			--投影点是二维的转三维z值与e_point保持一致
			e_vertical_point := st_setsrid(st_makepoint(st_x(e_vertical_point), st_y(e_vertical_point), st_z(e_point)),4326);		
		ELSE 
			s_vertical_point := geometry ( st_project ( geography ( e_point ), V_distance, radians( ang + 90 ) ) );
			e_vertical_point := geometry ( st_project ( geography ( e_point ), V_distance, radians( ang + 270 ) ) );
			--投影点是二维的转三维z值与e_point保持一致
			s_vertical_point := st_setsrid(st_makepoint(st_x(s_vertical_point), st_y(s_vertical_point), st_z(e_point)),4326);
			e_vertical_point := st_setsrid(st_makepoint(st_x(e_vertical_point), st_y(e_vertical_point), st_z(e_point)),4326);
				
		END IF;
	
		line_geo:=st_makeline(s_vertical_point, e_vertical_point);
	
		dump_geo.PATH [ 1 ]:= i+1;
		dump_geo.geom := line_geo;
		
		return next dump_geo; 				

	
	END LOOP;
	
	RETURN;

END;
$$ LANGUAGE plpgsql;

--在线段指定索引处生成垂线
--V_GEOM 需要生成垂线的几何
--V_index 点索引
--V_distance 垂线的长度
--V_flag 基于形状点扩展垂线的状态 0 左右两边同时扩展 1 右边扩展 -1 左边扩展
CREATE 
	OR REPLACE FUNCTION ST_line_index_vertical ( V_GEOM IN GEOMETRY, V_index IN INT, V_distance IN FLOAT, V_flag IN FLOAT DEFAULT 0 ) RETURNS geometry AS $$ DECLARE
	s_point geometry;
	e_point geometry;
	s_vertical_point geometry;
	e_vertical_point geometry;
	line_geo geometry;
	ang float8;
BEGIN
	IF	V_index > st_Numpoints ( V_GEOM ) THEN
			raise NOTICE'点索引超限！';
		RETURN NULL;		
	END IF;
	
--取第一个点
	s_point := ST_PointN ( V_GEOM, V_index-1);
--取第二个点
	e_point := ST_PointN ( V_GEOM, V_index);
--计算第一个点与正北的夹角
	ang := degrees( st_azimuth ( s_point, e_point ) );
--生成新的垂线
	IF	v_flag = - 1 THEN
		s_vertical_point := e_point;
		e_vertical_point := geometry ( st_project ( geography ( e_point ), V_distance, radians( ang + 90 ) ) );
		--投影点是二维的转三维z值与e_point保持一致
		e_vertical_point := st_setsrid(st_makepoint(st_x(s_vertical_point), st_y(s_vertical_point), st_z(e_point)),4326) ;		
	elsif v_flag = 1 THEN
		s_vertical_point := e_point;
		e_vertical_point := geometry ( st_project ( geography ( e_point ), V_distance, radians( ang + 270 ) ) );
		--投影点是二维的转三维z值与e_point保持一致
		e_vertical_point := st_setsrid(st_makepoint(st_x(e_vertical_point), st_y(e_vertical_point), st_z(e_point)),4326);		
	ELSE 
		s_vertical_point := geometry ( st_project ( geography ( e_point ), V_distance, radians( ang + 90 ) ) );
		e_vertical_point := geometry ( st_project ( geography ( e_point ), V_distance, radians( ang + 270 ) ) );
		--投影点是二维的转三维z值与e_point保持一致
		s_vertical_point := st_setsrid(st_makepoint(st_x(s_vertical_point), st_y(s_vertical_point), st_z(e_point)),4326);
		e_vertical_point := st_setsrid(st_makepoint(st_x(e_vertical_point), st_y(e_vertical_point), st_z(e_point)),4326);
			
	END IF;
	
	line_geo:=st_makeline(s_vertical_point, e_vertical_point);
		
	RETURN line_geo;
		
END;
$$ LANGUAGE plpgsql;


--在线段指定几何点处生成垂线
--line_GEOM 需要生成垂线的几何线
--point_geom 生成垂线的位置
--V_distance 垂线的长度
CREATE 
	OR REPLACE FUNCTION ST_line_geom_vertical (line_GEOM IN GEOMETRY, point_geom IN GEOMETRY, V_distance IN FLOAT) RETURNS geometry AS $$ DECLARE
	s_point geometry;
	e_point geometry;
	s_vertical_point geometry;
	e_vertical_point geometry;
	line_geo geometry;
	ang float8;
	rep_val float8;
	line_len float8;
	threshold_val float8 :=2;
	s_len float8;
	e_len float8;
BEGIN

	line_len := st_length ( geography ( line_GEOM ) );
	
	IF
		line_len < 2 THEN
			raise NOTICE'线长度小于阈值2米！';
		RETURN NULL;
		
	END IF;
--获得点在线上的百分比
	rep_val := ST_LineLocatePoint ( line_GEOM, point_geom );
--加减阈值后确定第二个点
	s_len := rep_val * line_len - threshold_val;
	e_len := rep_val * line_len + threshold_val;
	IF	s_len < 0 THEN
		s_point := ST_LineInterpolatePoint ( line_GEOM, e_len / line_len );
	ELSE 
		s_point := ST_LineInterpolatePoint ( line_GEOM, s_len / line_len );		
	END IF;
	
	e_point := point_geom;
	
--计算第一个点与正北的夹角
	ang := degrees( st_azimuth ( s_point, e_point ) );
--生成新的垂线
	s_vertical_point := geometry ( st_project ( geography ( e_point ), V_distance, radians( ang + 90 ) ) );
	e_vertical_point := geometry ( st_project ( geography ( e_point ), V_distance, radians( ang + 270 ) ) );
--投影点是二维的转三维z值与e_point保持一致
	s_vertical_point := st_setsrid ( st_makepoint ( st_x ( s_vertical_point ), st_y ( s_vertical_point ), st_z ( e_point ) ), 4326 );
	e_vertical_point := st_setsrid ( st_makepoint ( st_x ( e_vertical_point ), st_y ( e_vertical_point ), st_z ( e_point ) ), 4326 );
	line_geo := st_makeline ( s_vertical_point, e_vertical_point );
	
	RETURN line_geo;
		
END;
$$ LANGUAGE plpgsql;

--将输入点投影至线上 返回线上距离输入点最近内插的一个点
create or replace function st_project_pt_line(link_geo geometry,point_geo geometry)
  returns geometry as $$
declare
	lv_rate float8;
begin
	lv_rate := "public".ST_LineLocatePoint(link_geo,point_geo);
	if lv_rate > 1 then
		lv_rate := 1;
	end if;
	return "public".ST_LineInterpolatePoint(link_geo, lv_rate);
end;
$$language plpgsql;

--将输入点投影至面上 面转线 返回线上距离输入点最近内插的一个点
create or replace function st_project_pt_polygon(polygon_geo geometry,point_geo geometry)
  returns geometry as $$
declare
begin

	return "public".ST_LineInterpolatePoint("public".ST_ExteriorRing(polygon_geo),"public".ST_LineLocatePoint("public".ST_ExteriorRing(polygon_geo),point_geo));
		
end;
$$language plpgsql;

--根据指定的开始和结束点截取line（根据line的画线方向起点要小于开始点否则报错）
create or replace function st_split_line_by_point(line_geo geometry,start_point geometry,end_point geometry)
  returns geometry as $$
declare
begin

	return "public".st_linesubstring(line_geo, "public".st_linelocatepoint(line_geo, start_point), "public".st_linelocatepoint(line_geo, end_point));
		
end;
$$language plpgsql;


--给出线上的一个点，看在指定阈值范围是否能借到线上的形状点,优先借节点,如果有返回形状点否则返回输入点,
--0 表示节点 1 形状点
CREATE 
	OR REPLACE FUNCTION st_get_line_by_point ( line_geo geometry, line_point geometry, V_distance IN FLOAT DEFAULT 2 ) RETURNS geometry_dump AS $$ DECLARE
	dump_geo geometry_dump;
point_geo geometry;
BEGIN

--确定起点状态
	IF st_distance ( geography ( st_startpoint ( line_geo ) ), geography ( line_point ) ) <= V_distance THEN
		dump_geo.PATH [ 1 ]:= 0;
		dump_geo.geom := st_startpoint ( line_geo );
		RETURN dump_geo;		
	END IF;
--确定终点状态
	IF st_distance ( geography ( st_endpoint ( line_geo ) ), geography ( line_point ) ) <= V_distance THEN
		dump_geo.PATH [ 1 ]:= 0;
		dump_geo.geom := st_endpoint ( line_geo );
		RETURN dump_geo;		
	END IF;
	
--查找中间点
EXECUTE format('
	WITH tab AS (
		SELECT G
			.PATH [ 1 ] ID,
			"row_number" ( ) OVER ( PARTITION BY 1 ORDER BY G.PATH [ 1 ] ) sq,
			G.geom 
		FROM
			st_dumppoints ( $1 ) AS G 
		WHERE
			st_distance ( geography ( G.geom ), geography ( $2 ) ) <= $3 
		) SELECT
		geom
	FROM
		tab 
	WHERE
		sq = 1') INTO point_geo USING line_geo,line_point,V_distance;
	
	IF point_geo IS NULL THEN
		dump_geo.PATH [ 1 ]:= 1;
		dump_geo.geom := line_point;
	ELSE 
		dump_geo.PATH [ 1 ]:= 1;
		dump_geo.geom := point_geo;		
	END IF;
	
	RETURN dump_geo;
	
END;
$$ LANGUAGE plpgsql;


--拆分自相交线
--1.只能处理自相交一次的线多次自相交不考虑
--2.相交处存在相同的形状点不考虑
--将自相交线处理成3段两头是线段中间是环
--line_geo 自相交的线
--geometry_dump[] 返回按顺序拆分的几何数组
--使用：SELECT g.path[1] id,g.geom FROM	tmp T,unnest(st_split_intersection_line ( T.geometry )) G 
CREATE 
	OR REPLACE FUNCTION st_split_intersection_line (line_geo in geometry) RETURNS geometry_dump[] AS $$ DECLARE
	dump_geoms geometry_dump[];
	dump_geo geometry_dump;
	point_geo geometry;
	s_id1 int;
	e_id1 int;
	s_id2 int;
	e_id2 int;
	s_pt1_pro float8;
	e_pt1_pro float8;
	s_pt2_pro float8;
	e_pt2_pro float8;
BEGIN

--小于3个点不能构成自相交
	IF st_Numpoints ( line_geo ) < 3 or ST_IsSimple(line_geo) THEN
		dump_geo.PATH [ 1 ]:= 1;
		dump_geo.geom := line_geo;
		dump_geoms:=array_append( dump_geoms, dump_geo);
		RETURN dump_geoms;		
	END IF;
	
	
	
--查找相交记录
EXECUTE format('
	WITH tab AS (
	SELECT
		ST_LineLocatePoint ( $1, G.geom ) pt_pro,
		G.PATH [ 1 ] ID,
		G.geom 
	FROM st_dumppoints ( $1 ) AS G 
	),
	make_line AS (
	SELECT
		t1.pt_pro s_pt_pro,
		t2.pt_pro e_pt_pro,
		t1.ID s_id,
		t2.ID e_id,
		st_makeline ( t1.geom, t2.geom ) line_geo 
	FROM
		tab t1,
		tab t2 
	WHERE
		t1.ID = t2.ID - 1 
	) SELECT
	l1.s_pt_pro s_pt1_pro,
	l1.e_pt_pro e_pt1_pro,
	l1.s_id s_id1,
	l1.e_id e_id1,
	l2.s_pt_pro s_pt2_pro,
	l2.e_pt_pro e_pt2_pro,
	l2.s_id s_id2,
	l2.e_id e_id2,
	st_intersection ( l1.line_geo, l2.line_geo ) geom 
FROM
	make_line l1,
	make_line l2 
WHERE
	l1.s_id < l2.s_id 
	AND st_crosses ( l1.line_geo, l2.line_geo )') INTO s_pt1_pro,e_pt1_pro,s_id1,e_id1,s_pt2_pro,e_pt2_pro,s_id2,e_id2,point_geo USING line_geo;
	
	IF point_geo IS NULL THEN
		dump_geo.PATH [ 1 ]:= 1;
		dump_geo.geom := line_geo;
		dump_geoms:=array_append( dump_geoms, dump_geo);
	ELSE 
		dump_geo.PATH [ 1 ]:= 1;
		dump_geo.geom := st_addpoint(st_linesubstring(line_geo, 0, s_pt1_pro), point_geo);
		dump_geoms:=array_append( dump_geoms, dump_geo);
		dump_geo.PATH [ 1 ]:= 2;
		dump_geo.geom := st_addpoint(st_addpoint(st_linesubstring(line_geo, e_pt1_pro, s_pt2_pro), point_geo,0),point_geo,-1);
		dump_geoms:=array_append( dump_geoms, dump_geo);
		dump_geo.PATH [ 1 ]:= 3;
		dump_geo.geom := st_addpoint(st_linesubstring(line_geo, e_pt2_pro, 1), point_geo,0);	
		dump_geoms:=array_append( dump_geoms, dump_geo);
	END IF;
	
	RETURN dump_geoms;
	 EXCEPTION WHEN OTHERS THEN
	 dump_geo.PATH [ 1 ]:= 1;
		dump_geo.geom := line_geo;
		dump_geoms:=array_append( dump_geoms, dump_geo);
            RETURN dump_geoms;
	
END;
$$ LANGUAGE plpgsql;


--按指定位四舍五入几何坐标,只对几种简单的几何（点、线、面）类型进行处理
--geom     	需要处理的几何
--sizeXY    XY保留的位数（默认保留8位）
--sizeZ  	Z保留的位数（默认保留3位）
--geometry 	返回按指定位截取的几何
--使用：	SELECT st_round_geom(geom,8,3) as geo1,st_round_geom(geom) as geo2
CREATE 
	OR REPLACE FUNCTION st_round_geom (geom in geometry,sizeXY in INT DEFAULT 8, sizeZ in INT DEFAULT 3) RETURNS geometry AS $$ DECLARE
	new_geom geometry;
	srid integer;	
BEGIN

	srid := st_srid(geom);
	
	IF srid = 0 THEN
		srid := 4326;
	end if;

	IF geometrytype(geom) = 'POINT' THEN
	
		IF st_ndims ( geom ) = 2 THEN
			RETURN st_setsrid(ST_MakePoint(round(st_x(geom)::numeric,sizeXY), round(st_y(geom)::numeric,sizeXY)),srid);
		elsif st_ndims ( geom ) = 3 THEN
			RETURN st_setsrid(ST_MakePoint(round(st_x(geom)::numeric,sizeXY), round(st_y(geom)::numeric,sizeXY), round(st_z(geom)::numeric,sizeZ)),srid);
		ELSE	
			RETURN geom;
		END if;
		
	elsif geometrytype(geom) = 'LINESTRING' THEN		

		EXECUTE format('WITH tab AS (
			SELECT
				1 group_pid,
				G.PATH [ 1 ] ID,
				CASE
					st_ndims ( $1 ) 
					WHEN 2 THEN
					st_makepoint ( round( st_x ( geom ) :: NUMERIC, $2 ), round( st_y ( geom ) :: NUMERIC, $2 ) ) 
					WHEN 3 THEN
					st_makepoint (
						round( st_x ( geom ) :: NUMERIC, $2 ),
						round( st_y ( geom ) :: NUMERIC, $2 ),
						round( st_z ( geom ) :: NUMERIC, $3 ) 
					) ELSE geom 
				END geom
			FROM			
				st_dumppoints ( $1 ) AS G
				) SELECT			
				st_makeline ( string_to_array( str_geo, '','' ) ) geom 
			FROM
				( SELECT group_pid, string_agg (geom :: TEXT, '','' ORDER BY ID ) str_geo FROM tab GROUP BY group_pid ) T') INTO new_geom USING geom,sizeXY,sizeZ;
		
		RETURN st_setsrid(new_geom, srid);

	elsif geometrytype(geom) = 'POLYGON' THEN		

		EXECUTE format('WITH tab AS (
			SELECT
				1 group_pid,
				G.PATH [ 1 ] ID,
				CASE
					st_ndims ( $1 ) 
					WHEN 2 THEN
					st_makepoint ( round( st_x ( geom ) :: NUMERIC, $2 ), round( st_y ( geom ) :: NUMERIC, $2 ) ) 
					WHEN 3 THEN
					st_makepoint (
						round( st_x ( geom ) :: NUMERIC, $2 ),
						round( st_y ( geom ) :: NUMERIC, $2 ),
						round( st_z ( geom ) :: NUMERIC, $3 ) 
					) ELSE geom 
				END geom
			FROM			
				st_dumppoints ( $1 ) AS G
				) SELECT			
				st_makeline ( string_to_array( str_geo, '','' ) ) geom 
			FROM
				( SELECT group_pid, string_agg (geom :: TEXT, '','' ORDER BY ID ) str_geo FROM tab GROUP BY group_pid ) T') INTO new_geom USING geom,sizeXY,sizeZ;
		
		RETURN st_polygon(new_geom, srid);
				
	ELSE	
	
		RETURN geom;
		
	END IF; 
	 
END;
$$ LANGUAGE plpgsql;



--按指定位截取几何坐标,只对几种简单的几何（点、线、面）类型进行处理
--geom     	需要处理的几何
--sizeXY    XY保留的位数（默认保留7位）
--sizeZ  	Z保留的位数（默认保留2位）
--geometry 	返回按指定位截取的几何
--使用：	SELECT st_round_geom(geom,7,2) as geo1,st_round_geom(geom) as geo2
CREATE 
	OR REPLACE FUNCTION st_trunc_geom (geom in geometry,sizeXY in INT DEFAULT 7, sizeZ in INT DEFAULT 2) RETURNS geometry AS $$ DECLARE
	new_geom geometry;
	srid integer;	
BEGIN

	srid := st_srid(geom);
	
	IF srid = 0 THEN
		srid := 4326;
	end if;

	IF geometrytype(geom) = 'POINT' THEN
	
		IF st_ndims ( geom ) = 2 THEN
			RETURN st_setsrid(ST_MakePoint(trunc(st_x(geom)::numeric,sizeXY), trunc(st_y(geom)::numeric,sizeXY)),srid);
		elsif st_ndims ( geom ) = 3 THEN
			RETURN st_setsrid(ST_MakePoint(trunc(st_x(geom)::numeric,sizeXY), trunc(st_y(geom)::numeric,sizeXY), trunc(st_z(geom)::numeric,sizeZ)),srid);
		ELSE	
			RETURN geom;
		END if;
		
	elsif geometrytype(geom) = 'LINESTRING' THEN		

		EXECUTE format('WITH tab AS (
			SELECT
				1 group_pid,
				G.PATH [ 1 ] ID,
				CASE
					st_ndims ( $1 ) 
					WHEN 2 THEN
					st_makepoint ( trunc( st_x ( geom ) :: NUMERIC, $2 ), trunc( st_y ( geom ) :: NUMERIC, $2 ) ) 
					WHEN 3 THEN
					st_makepoint (
						trunc( st_x ( geom ) :: NUMERIC, $2 ),
						trunc( st_y ( geom ) :: NUMERIC, $2 ),
						trunc( st_z ( geom ) :: NUMERIC, $3 ) 
					) ELSE geom 
				END geom
			FROM			
				st_dumppoints ( $1 ) AS G
				) SELECT			
				st_makeline ( string_to_array( str_geo, '','' ) ) geom 
			FROM
				( SELECT group_pid, string_agg (geom :: TEXT, '','' ORDER BY ID ) str_geo FROM tab GROUP BY group_pid ) T') INTO new_geom USING geom,sizeXY,sizeZ;
		
		RETURN st_setsrid(new_geom, srid);

	elsif geometrytype(geom) = 'POLYGON' THEN		

		EXECUTE format('WITH tab AS (
			SELECT
				1 group_pid,
				G.PATH [ 1 ] ID,
				CASE
					st_ndims ( $1 ) 
					WHEN 2 THEN
					st_makepoint ( trunc( st_x ( geom ) :: NUMERIC, $2 ), trunc( st_y ( geom ) :: NUMERIC, $2 ) ) 
					WHEN 3 THEN
					st_makepoint (
						trunc( st_x ( geom ) :: NUMERIC, $2 ),
						trunc( st_y ( geom ) :: NUMERIC, $2 ),
						trunc( st_z ( geom ) :: NUMERIC, $3 ) 
					) ELSE geom 
				END geom
			FROM			
				st_dumppoints ( $1 ) AS G
				) SELECT			
				st_makeline ( string_to_array( str_geo, '','' ) ) geom 
			FROM
				( SELECT group_pid, string_agg (geom :: TEXT, '','' ORDER BY ID ) str_geo FROM tab GROUP BY group_pid ) T') INTO new_geom USING geom,sizeXY,sizeZ;
		
		RETURN st_polygon(new_geom, srid);
				
	ELSE	
	
		RETURN geom;
		
	END IF; 
	 
END;
$$ LANGUAGE plpgsql;


-- 传入高斯的线，扩展后，返回高斯坐标的线
CREATE 
	OR REPLACE FUNCTION ST_line_extend ( line_GEOM IN GEOMETRY, nMeshID int4, V_distance IN FLOAT, v_flag IN INTEGER ) RETURNS geometry AS $$ DECLARE
	-- 对应的球面坐标
	lv_geography geometry;
	lv_geography_extend geometry;
BEGIN
	lv_geography := WGS84TransformGaussian(line_GEOM, nMeshID);
	lv_geography_extend := ST_line_extend(lv_geography,V_distance,v_flag);
	return ST_SetSRID(gaussianTransformWGS84(lv_geography_extend, nMeshID), 4326);
END;
$$ LANGUAGE plpgsql;

--在线段起点或者终点扩展一段距离
--line_GEOM 需要扩展的几何线
--V_distance 延长的距离
--v_flag 确定是在起点或者终点扩展 -1 起点 0 两端 1 终点
CREATE 
	OR REPLACE FUNCTION ST_line_extend ( line_GEOM IN GEOMETRY, V_distance IN FLOAT, v_flag IN INTEGER DEFAULT 0 ) RETURNS geometry AS $$ DECLARE
	s_point geometry;
	e_point geometry;
	new_point geometry;
	new_line geometry;
	ang float8;
BEGIN

	--起点扩展
	IF v_flag = -1 THEN
		s_point := ST_PointN ( line_GEOM, 1 );
		e_point := ST_PointN ( line_GEOM, 2 );
		--计算第一个点与正北的夹角
		ang := degrees( st_azimuth ( s_point, e_point ) );
		--生成新的扩展点
		new_point := geometry ( st_project ( geography ( s_point ), V_distance, radians( ang + 180 ) ) );
		--投影点是二维的，转三维z值与s_point保持一致
		new_point := st_setsrid ( st_makepoint ( st_x ( new_point ), st_y ( new_point ), st_z ( s_point ) ), 4326 );
		RETURN st_addpoint ( line_GEOM, new_point, 0 );
	--终点扩展	
	elsif v_flag = 1 THEN	
		s_point := ST_PointN ( line_GEOM, st_numpoints ( line_GEOM ) );
		e_point := ST_PointN ( line_GEOM, st_numpoints ( line_GEOM ) - 1 );	
		--计算第一个点与正北的夹角
		ang := degrees( st_azimuth ( s_point, e_point ) );
		--生成新的扩展点
		new_point := geometry ( st_project ( geography ( s_point ), V_distance, radians( ang + 180 ) ) );
		--投影点是二维的，转三维z值与s_point保持一致
		new_point := st_setsrid ( st_makepoint ( st_x ( new_point ), st_y ( new_point ), st_z ( s_point ) ), 4326 );
		RETURN st_addpoint ( line_GEOM, new_point);
	--两端扩展	
	ELSE 
	
		--在起点扩展
		s_point := ST_PointN ( line_GEOM, 1 );
		e_point := ST_PointN ( line_GEOM, 2 );	
		--计算第一个点与正北的夹角
		ang := degrees( st_azimuth ( s_point, e_point ) );
		--生成新的扩展点
		new_point := geometry ( st_project ( geography ( s_point ), V_distance, radians( ang + 180 ) ) );
		--投影点是二维的，转三维z值与s_point保持一致
		new_point := st_setsrid ( st_makepoint ( st_x ( new_point ), st_y ( new_point ), st_z ( s_point ) ), 4326 );
		new_line := st_addpoint ( line_GEOM, new_point, 0 );

		--在终点扩展
		s_point := ST_PointN ( line_GEOM, st_numpoints ( line_GEOM ) );
		e_point := ST_PointN ( line_GEOM, st_numpoints ( line_GEOM ) - 1 );	
		--计算第一个点与正北的夹角
		ang := degrees( st_azimuth ( s_point, e_point ) );
		--生成新的扩展点
		new_point := geometry ( st_project ( geography ( s_point ), V_distance, radians( ang + 180 ) ) );
		--投影点是二维的，转三维z值与s_point保持一致
		new_point := st_setsrid ( st_makepoint ( st_x ( new_point ), st_y ( new_point ), st_z ( s_point ) ), 4326 );
		RETURN st_addpoint ( new_line, new_point);

	
	END IF;	

	
END;
$$ LANGUAGE plpgsql;


/**
 * 已知点、线段，求垂足
 * @param {LineSegment} line 线段；[[经度,纬度],[经度,纬度]]；例：[[116.01,40.01],[116.52,40.01]]
 * @param {LonLat} p 点；[经度,纬度]；例：[116.35,40.08]
 *
 * @return {LonLat} point 返回垂足坐标
 */
 CREATE 
	OR REPLACE FUNCTION ST_FootPoint (v_line IN GEOMETRY,v_point IN GEOMETRY) RETURNS geometry AS $$ DECLARE
	pt_x FLOAT;
	pt_y FLOAT;
	s_x FLOAT;
	s_y FLOAT;
	e_x FLOAT;
	e_y FLOAT;
	x FLOAT;
	y FLOAT;
	dx FLOAT;
	dy FLOAT;
	d1 FLOAT;
	d2 FLOAT;
	u FLOAT;	
BEGIN 

	pt_x := st_x(v_point);
	pt_y := st_y(v_point);
	s_x := st_x(st_startpoint(v_line));
	s_y := st_y(st_startpoint(v_line));
	e_x := st_x(st_endpoint(v_line));
	e_y := st_y(st_endpoint(v_line));
	
	dx := e_x - s_x;
	dy := e_y - s_y;
--当起终点是环时用pg的投影获取垂足点
	IF dx = 0.0 AND dy = 0.0 THEN
		return st_setsrid(ST_LineInterpolatePoint(v_line, ST_LineLocatePoint(v_line,v_point)),4326);
	END IF;		
	d1 := dx * (pt_x - s_x) + dy * (pt_y - s_y);
	d2 := dx * dx + dy * dy;
	u := d1 / d2;
	x := (s_x + u * dx);
	y := (s_y + u * dy);
	
	RETURN st_setsrid(st_makepoint(x, y),4326);

END;
$$ LANGUAGE plpgsql;


  /*
  //0:和线相离
  //1:在线上
  //2:落在线段起点
  //3:落在线段终点
  */

CREATE 
	OR REPLACE FUNCTION ST_JudgePointToLine(v_line IN GEOMETRY,v_point IN GEOMETRY) RETURNS INT AS $$ DECLARE
  
  SX  FLOAT;
  SY  FLOAT;
  EX  FLOAT;
  EY  FLOAT;
  PX  FLOAT;
  PY  FLOAT;
  
    DX    FLOAT;
    DY    FLOAT;
    DX1   FLOAT;
    DY1   FLOAT;
    DX2   FLOAT;
    DY2   FLOAT;
    A     FLOAT;
    B     FLOAT;
    C     FLOAT;
    S_DIS FLOAT;
    E_DIS FLOAT;
	
	pt geometry;
  
  BEGIN
  
	pt := ST_FootPoint(v_line,v_point);
  
    S_DIS := st_distance(geography(pt), geography(st_startpoint(v_line)));
    E_DIS := st_distance(geography(pt), geography(st_endpoint(v_line)));
	
	px := st_x(pt);
	py := st_y(pt);
	sx := st_x(st_startpoint(v_line));
	sy := st_y(st_startpoint(v_line));
	ex := st_x(st_endpoint(v_line));
	ey := st_y(st_endpoint(v_line));
	
  
    DX := EX - SX;
    DY := EY - SY;
  
    DX1 := PX - SX;
    DY1 := PY - SY;
  
    DX2 := PX - EX;
    DY2 := PY - EY;
  
    --如果两数的差值小于1.0E-10，是因为系统误差造成的，应该消除 
    IF ABS(DX) < 1.0E-10 THEN
      DX := 0;
    END IF;
  
    IF ABS(DY) < 1.0E-10 THEN
      DY := 0;
    END IF;
  
    IF ABS(DX1) < 1.0E-10 THEN
      DX1 := 0;
    END IF;
  
    IF ABS(DY1) < 1.0E-10 THEN
      DY1 := 0;
    END IF;
  
    IF ABS(DX2) < 1.0E-10 THEN
      DX2 := 0;
    END IF;
    IF ABS(DY2) < 1.0E-10 THEN
      DY2 := 0;
    END IF;
  
    A := DX * DY1 - DY * DX1;
    B := DX1 * (DX1 - DX);
    C := DY1 * (DY1 - DY);
  
    IF ABS(DX1) < 1.0E-6 AND ABS(DY1) < 1.0E-6 THEN
      RETURN 2;
    ELSIF ABS(DX2) < 1.0E-6 AND ABS(DY2) < 1.0E-6 THEN
      RETURN 3;
    ELSIF S_DIS < 1.0E-4 THEN
      RETURN 2;
    ELSIF E_DIS < 1.0E-4 THEN
      RETURN 3;
    ELSIF (ABS(A) <= 1.0E-7) AND (B < 0 OR C < 0) THEN
      RETURN 1;
    ELSE
      RETURN 0;
    END IF;
END;
$$ LANGUAGE plpgsql;

--判断两条线段的画线方向是否一致
--line1 线段1
--line2 线段2
--返回值 0 方向相反 1 方向相同
CREATE OR REPLACE FUNCTION Check_Line_Direction( line1 geometry,  line2 geometry)RETURNS INT AS $$
DECLARE
    line1Start geometry;
    line1End geometry;
    line2Start geometry;
    line2End geometry;
    line1Vector geometry;
    line2Vector geometry;
    dotProduct DOUBLE PRECISION;
    line1Length DOUBLE PRECISION;
    line2Length DOUBLE PRECISION;
BEGIN
    -- 获取线段1的起点和终点
    line1Start := ST_StartPoint(line1);
    line1End := ST_EndPoint(line1);
    
    -- 获取线段2的起点和终点
    line2Start := ST_StartPoint(line2);
    line2End := ST_EndPoint(line2);

    -- 计算线段1的向量
    line1Vector := st_setsrid(st_makepoint(ST_X(line1End) - ST_X(line1Start), ST_y(line1End) - ST_y(line1Start)),4326);

    -- 计算线段2的向量
    line2Vector := st_setsrid(st_makepoint(ST_X(line2End) - ST_X(line2Start), ST_y(line2End) - ST_y(line2Start)),4326);

    -- 计算两个向量的点积
    dotProduct := ST_X(line1Vector) * ST_X(line2Vector) + ST_Y(line1Vector) * ST_Y(line2Vector) ;

    -- 计算线段1和线段2的长度
    line1Length := ST_Length(geography(line1));
    line2Length := ST_Length(geography(line2));

    -- 判断两条线段画线方向是否一致
    IF dotProduct / (line1Length * line2Length) > 0 THEN
        RETURN 1;
    ELSE
        RETURN 0;
    END IF;
	
END;
$$ LANGUAGE plpgsql;
