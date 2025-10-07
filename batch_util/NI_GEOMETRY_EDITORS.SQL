/*
*************************************************************************************************************
*******************函数规范：	1.函数名以 NI_ 开头采用驼峰命名法
*******************				2.传入的参数以 V_ 开头
*******************				3.函数前说明函数功能及参数意义
*******************				4.函数的使用给出测试用例
*******************				5.函数创建好后要在下面写出概要方便大家查找
*************************************************************************************************************
*/

/*
************************************************************************************************************
*******************以下函数概要：	
*******************		--基于两个索引点截取线段
*******************		GEOMETRY NI_Split_Line_By_Offset(INT, INT, GEOMETRY)
*******************		--返回线段起点垂线
*******************		GEOMETRY NI_Line_StartPoint_Vertical (GEOMETRY, FLOAT,FLOAT)
*******************		--返回线段终点垂线
*******************		GEOMETRY NI_Line_EndPoint_Vertical (GEOMETRY, FLOAT,FLOAT)
*******************		--返回线段区间点的垂线
*******************		GEOMETRY NI_Line_MidPoint_Vertical (GEOMETRY,INT, FLOAT,FLOAT)
*******************		--根据线段的点生成指定长度的垂线集合
*******************		geometry_dump GEOMETRY NI_Line_Point_Vertical (GEOMETRY, FLOAT,FLOAT)
*******************		--在线段起点或者终点扩展一段距离
*******************		geometry NI_Line_Extend (GEOMETRY, FLOAT, INTEGER)
*******************		--等距离散
*******************		geometry NI_Isometric_Discrete (GEOMETRY, FLOAT )
*******************		--判断点与线段的位置关系
*******************		INT NI_Point_by_Line_Side (GEOMETRY, GEOMETRY )
*******************		--获取线段的投影点
*******************		geometry_dump NI_Point_Project_line_PointDump (GEOMETRY, GEOMETRY,  FLOAT) 
*******************		--求折线上投影点位置的切线向量
*******************		geometry NI_Point_project_Line_Tangent (GEOMETRY, GEOMETRY, FLOAT )
*******************		--获取线段的投影点在线上的正北夹角
*******************		FLOAT NI_Point_Project_line_Ang ( V_Line_GEOM IN GEOMETRY, V_Point_GEOM IN GEOMETRY) 
*******************		--在起点、中点、终点生成指定长度的垂线集合
*******************		geometry_dump NI_Line_S_Point_E_Vertical ( GEOMETRY, FLOAT, FLOAT DEFAULT 0 ) 
*******************		--判断两条线段的画线方向是否相同
*******************		INTEGER NI_line_direction_if_same (  GEOMETRY, GEOMETRY )  
*******************		--获取一条线段在另一条线段的相交部分的长度
*******************		FLOAT NI_line_intersection_len ( GEOMETRY, GEOMETRY )  
*******************		
*******************		
*******************	
*************************************************************************************************************
*/


--基于两个索引点截取线段
--V_S_Offset 起点索引
--V_E_Offset 结束索引
--V_Line_Geom 抽取的几何
--返回原几何上抽取的新几何
--select link_pid,st_astext(NI_Split_Line_By_Offset(0,5,geometry(geometry))) str from rd_link;
CREATE 
	OR REPLACE FUNCTION NI_Split_Line_By_Offset ( V_S_Offset IN INT, V_E_Offset IN INT, V_Line_Geom IN GEOMETRY ) RETURNS GEOMETRY AS $$ DECLARE
	point_num INT;
	array_geom geometry [] ;
BEGIN

--获取几何点数
	point_num := st_Numpoints ( V_Line_Geom );
	
	IF	V_Line_Geom IS NULL OR V_S_Offset = V_E_Offset OR V_S_Offset < 1 OR V_E_Offset > point_num THEN
		
		raise NOTICE'输入几何不能为空，参数一不能大于参数二且小于1，参数二不能大于几何点数！';	
		RETURN NULL;
		
	END IF;	

	FOR I IN V_S_Offset..V_E_Offset	LOOP
	
		array_geom := array_append(array_geom,ST_PointN ( V_Line_Geom, I ));
	
	END LOOP;
	
	RETURN ST_MakeLine ( array_geom );

END;
$$ LANGUAGE plpgsql;

--返回线段起点垂线
--V_Line_Geom 需要生成垂线的几何
--V_distance 垂线的长度
--V_flag 基于形状点扩展垂线的状态 0 左右两边同时扩展 1 右边扩展 -1 左边扩展 
--select link_pid,st_astext(NI_Line_StartPoint_Vertical(geometry(geometry),10,0)) str from rd_link;
CREATE 
	OR REPLACE FUNCTION NI_Line_StartPoint_Vertical ( V_Line_Geom IN GEOMETRY, V_distance IN FLOAT, V_flag IN FLOAT DEFAULT 0 ) RETURNS geometry AS $$ DECLARE
	s_point geometry;
	m_point geometry;
	e_point geometry;
	s_vertical_point geometry;
	e_vertical_point geometry;
	line_geo geometry;
	split_geo geometry;
	tangent_geo geometry;
	ang float8;
	point_num INT;
	dump_geo geometry_dump;
	n_dim INTEGER;
BEGIN

--取第一个点
	s_point := ST_PointN ( V_Line_Geom, 1 );
--取第二个点
	e_point := ST_PointN ( V_Line_Geom, 2 );
	
--计算第一个点与正北的夹角
	ang := degrees( st_azimuth ( e_point, s_point ) );
--几何维度	
	n_dim := st_ndims(V_Line_Geom);
	
	IF	v_flag = - 1 THEN
	
		s_vertical_point := s_point;
		e_vertical_point := geometry ( st_project ( geography ( s_point ), V_distance, radians( ang + 90 ) ) );

--投影点是二维的转三维z值与e_point保持一致
		IF n_dim = 3 THEN
			e_vertical_point := st_setsrid ( st_makepoint ( st_x ( e_vertical_point ), st_y ( e_vertical_point ), st_z ( s_point ) ), 4326 );
		END IF;
		
	elsif v_flag = 1 THEN
	
		s_vertical_point := s_point;
		e_vertical_point := geometry ( st_project ( geography ( s_point ), V_distance, radians( ang + 270 ) ) );
		
--投影点是二维的转三维z值与e_point保持一致
		IF n_dim = 3 THEN
			e_vertical_point := st_setsrid ( st_makepoint ( st_x ( e_vertical_point ), st_y ( e_vertical_point ), st_z ( s_point ) ), 4326 );
		END IF;
	ELSE 
	
		s_vertical_point := geometry ( st_project ( geography ( s_point ), V_distance, radians( ang + 90 ) ) );
		e_vertical_point := geometry ( st_project ( geography ( s_point ), V_distance, radians( ang + 270 ) ) );
		
--投影点是二维的转三维z值与e_point保持一致
		IF n_dim = 3 THEN
			s_vertical_point := st_setsrid ( st_makepoint ( st_x ( s_vertical_point ), st_y ( s_vertical_point ), st_z ( s_point ) ), 4326 );
			e_vertical_point := st_setsrid ( st_makepoint ( st_x ( e_vertical_point ), st_y ( e_vertical_point ), st_z ( s_point ) ), 4326 );
		END IF;	
	END IF;
	
--构造起点垂线返回
	RETURN st_setsrid(st_makeline ( s_vertical_point, e_vertical_point ),4326);
		
END;
$$ LANGUAGE plpgsql;

--返回线段终点垂线
--V_Line_Geom 需要生成垂线的几何
--V_distance 垂线的长度
--V_flag 基于形状点扩展垂线的状态 0 左右两边同时扩展 1 右边扩展 -1 左边扩展 
--select link_pid,st_astext(NI_Line_EndPoint_Vertical(geometry(geometry),10,0)) str from rd_link;
CREATE 
	OR REPLACE FUNCTION NI_Line_EndPoint_Vertical ( V_Line_Geom IN GEOMETRY, V_distance IN FLOAT, V_flag IN FLOAT DEFAULT 0 ) RETURNS geometry AS $$ DECLARE
	
	s_point geometry;
	e_point geometry;
	s_vertical_point geometry;
	e_vertical_point geometry;
	ang float8;
	point_num INT;
	n_dim INTEGER;
BEGIN

--获取点数
	point_num := st_Numpoints ( V_Line_Geom );
	
--取倒数第2个点
	s_point := ST_PointN ( V_Line_Geom, point_num - 1 );
	
--取终点
	e_point := ST_PointN ( V_Line_Geom, point_num );
	
--计算第二个点与正北的夹角
	ang := degrees( st_azimuth ( s_point, e_point ) );
	
--几何维度	
	n_dim := st_ndims(V_Line_Geom);	
	
--生成新的垂线
	IF v_flag = - 1 THEN
	
		s_vertical_point := e_point;
		e_vertical_point := geometry ( st_project ( geography ( e_point ), V_distance, radians( ang + 90 ) ) );
		
--投影点是二维的转三维z值与e_point保持一致
		IF n_dim = 3 THEN
			e_vertical_point := st_setsrid ( st_makepoint ( st_x ( e_vertical_point ), st_y ( e_vertical_point ), st_z ( e_point ) ), 4326 );
		END IF;
		
	elsif v_flag = 1 THEN
		s_vertical_point := e_point;
		e_vertical_point := geometry ( st_project ( geography ( e_point ), V_distance, radians( ang + 270 ) ) );
		
--投影点是二维的转三维z值与e_point保持一致
		IF n_dim = 3 THEN
			e_vertical_point := st_setsrid ( st_makepoint ( st_x ( e_vertical_point ), st_y ( e_vertical_point ), st_z ( e_point ) ), 4326 );
		END IF;
	ELSE 
		s_vertical_point := geometry ( st_project ( geography ( e_point ), V_distance, radians( ang + 90 ) ) );
		e_vertical_point := geometry ( st_project ( geography ( e_point ), V_distance, radians( ang + 270 ) ) );

--投影点是二维的转三维z值与e_point保持一致
		IF n_dim = 3 THEN
			s_vertical_point := st_setsrid ( st_makepoint ( st_x ( s_vertical_point ), st_y ( s_vertical_point ), st_z ( e_point ) ), 4326 );
			e_vertical_point := st_setsrid ( st_makepoint ( st_x ( e_vertical_point ), st_y ( e_vertical_point ), st_z ( e_point ) ), 4326 );
		END IF;
			
	END IF;
	
--构造起点垂线返回
	RETURN st_setsrid ( st_makeline ( s_vertical_point, e_vertical_point ), 4326 );
		
END;
$$ LANGUAGE plpgsql;


--返回线段区间点的垂线
--V_Line_Geom 需要生成垂线的几何
--V_Offset 线上点索引号
--V_distance 垂线的长度
--V_flag 基于形状点扩展垂线的状态 0 左右两边同时扩展 1 右边扩展 -1 左边扩展 
--select link_pid,st_astext(NI_Line_MidPoint_Vertical(geometry(geometry),10,0)) str from rd_link;
CREATE 
	OR REPLACE FUNCTION NI_Line_MidPoint_Vertical ( V_Line_Geom IN GEOMETRY,V_Offset IN INT, V_distance IN FLOAT, V_flag IN FLOAT DEFAULT 0 ) RETURNS geometry AS $$ DECLARE
	
	s_point geometry;
	m_point geometry;
	e_point geometry;
	s_vertical_point geometry;
	e_vertical_point geometry;
	line_geo geometry;
	split_geo geometry;
	tangent_geo geometry;
	ang float8;
	point_num INT;
	n_dim INTEGER;
BEGIN

	--获取点数
	point_num := st_Numpoints ( V_Line_Geom );

	--判断参数是否合法
	IF	V_Line_Geom IS NULL OR V_Offset < 2 OR  V_Offset >= point_num THEN
		
		raise NOTICE'输入几何不能为空，参数二不能小于2且不能大于等于几何点数！';	
		RETURN NULL;
		
	END IF;	
	
	--取第一个点
	s_point := ST_PointN ( V_Line_Geom, V_Offset-1 );
	--取处理点
	m_point := ST_PointN ( V_Line_Geom, V_Offset );
	--取第二个点
	e_point := ST_PointN ( V_Line_Geom, V_Offset + 1 );
		
	--获取部分线段
	split_geo:=NI_Split_Line_By_Offset(V_Offset-1,V_Offset+1,V_Line_Geom);
		
	--获取处理点的切向量
	tangent_geo:=NI_Point_project_Line_Tangent(split_geo,m_point);
		
	--新赋值起始点
	s_point := st_startpoint(tangent_geo);
	e_point := m_point;
		
	--计算第二个点与正北的夹角		
	ang := degrees( st_azimuth ( s_point, e_point ) );
	
	--几何维度	
	n_dim := st_ndims(V_Line_Geom);	
	
	--生成新的垂线
	IF	v_flag = - 1 THEN
	
		s_vertical_point := e_point;
		e_vertical_point := geometry ( st_project ( geography ( e_point ), V_distance, radians( ang + 90 ) ) );	
			
		--投影点是二维的转三维z值与e_point保持一致
		IF n_dim = 3 THEN
			e_vertical_point := st_setsrid(st_makepoint(st_x(e_vertical_point), st_y(e_vertical_point), st_z(e_point)),4326) ;
		END IF;
		
	elsif v_flag = 1 THEN
	
		s_vertical_point := e_point;
		e_vertical_point := geometry ( st_project ( geography ( e_point ), V_distance, radians( ang + 270 ) ) );
		
		--投影点是二维的转三维z值与e_point保持一致
		IF n_dim = 3 THEN
			e_vertical_point := st_setsrid(st_makepoint(st_x(e_vertical_point), st_y(e_vertical_point), st_z(e_point)),4326);
		END IF;	
		
	ELSE 
	
		s_vertical_point := geometry ( st_project ( geography ( e_point ), V_distance, radians( ang + 90 ) ) );
		e_vertical_point := geometry ( st_project ( geography ( e_point ), V_distance, radians( ang + 270 ) ) );
			
		--投影点是二维的转三维z值与e_point保持一致
		IF n_dim = 3 THEN
			s_vertical_point := st_setsrid(st_makepoint(st_x(s_vertical_point), st_y(s_vertical_point), st_z(e_point)),4326);
			e_vertical_point := st_setsrid(st_makepoint(st_x(e_vertical_point), st_y(e_vertical_point), st_z(e_point)),4326);
		END IF;	
		
	END IF;	

	
	--构造起点垂线返回
	RETURN st_setsrid ( st_makeline ( s_vertical_point, e_vertical_point ), 4326 );
		
END;
$$ LANGUAGE plpgsql;


--根据线段的点生成指定长度的垂线集合
--V_GEOM 需要生成垂线的几何
--V_distance 垂线的长度
--V_flag 基于形状点扩展垂线的状态 0 左右两边同时扩展 1 右边扩展 -1 左边扩展
--返回所线段所有形状点的垂线集合
--select link_pid,g.path[1] id,g.geom from had_link,NI_Line_Point_Vertical(geometry,10,-1) g 
CREATE 
	OR REPLACE FUNCTION NI_Line_Point_Vertical ( V_Line_Geom IN GEOMETRY, V_Distance IN FLOAT, V_flag IN FLOAT DEFAULT 0 ) RETURNS SETOF geometry_dump AS $$ DECLARE
	s_point geometry;
	m_point geometry;
	e_point geometry;
	s_vertical_point geometry;
	e_vertical_point geometry;
	line_geo geometry;
	split_geo geometry;
	tangent_geo geometry;
	ang float8;
	point_num INT;
	dump_geo geometry_dump;
BEGIN


	--获取点数
	point_num := st_Numpoints ( V_Line_Geom );
	
	--处理起点
	--*****************************
	
	line_geo:=NI_Line_StartPoint_Vertical(V_Line_Geom, V_Distance ,V_flag);

	dump_geo.PATH [ 1 ]:= 1;
	dump_geo.geom := line_geo;
			
	return next dump_geo;
	--*****************************	
	
	--处理中间点
	FOR i IN 2..point_num - 1	LOOP
			
		line_geo:=NI_Line_MidPoint_Vertical(V_Line_Geom,i, V_Distance ,V_flag);
	
		dump_geo.PATH [ 1 ]:= i;
		dump_geo.geom := line_geo;
		
		return next dump_geo; 				

	
	END LOOP;
	
	--处理最后点
	--*****************************
		
	line_geo:=NI_Line_EndPoint_Vertical(V_Line_Geom, V_Distance ,V_flag);
	
	dump_geo.PATH [ 1 ]:= point_num;
	dump_geo.geom := line_geo;
		
	return next dump_geo; 
	
	--******************************
	
	RETURN;

END;
$$ LANGUAGE plpgsql;



--在线段起点或者终点扩展一段距离
--V_Line_Geom 需要扩展的几何线
--V_distance 延长的距离
--v_flag 确定是在起点或者终点扩展 -1 起点 0 两端 1 终点
CREATE 
	OR REPLACE FUNCTION NI_Line_Extend ( V_Line_Geom IN GEOMETRY, V_distance IN FLOAT, v_flag IN INTEGER DEFAULT 0 ) RETURNS geometry AS $$ DECLARE
	s_point geometry;
	e_point geometry;
	new_point geometry;
	new_line geometry;
	ang float8;
BEGIN

	--起点扩展
	IF v_flag = -1 THEN
	
		s_point := ST_PointN ( V_Line_Geom, 1 );
		e_point := ST_PointN ( V_Line_Geom, 2 );
		
		--计算第一个点与正北的夹角
		ang := degrees( st_azimuth ( s_point, e_point ) );
		
		--生成新的扩展点
		new_point := geometry ( st_project ( geography ( s_point ), V_distance, radians( ang + 180 ) ) );
		
		--投影点是二维的，转三维z值与s_point保持一致
		new_point := st_setsrid ( st_makepoint ( st_x ( new_point ), st_y ( new_point ), st_z ( s_point ) ), 4326 );
		RETURN st_addpoint ( V_Line_Geom, new_point, 0 );
		
	--终点扩展	
	elsif v_flag = 1 THEN
	
		s_point := ST_PointN ( V_Line_Geom, st_numpoints ( V_Line_Geom ) );
		e_point := ST_PointN ( V_Line_Geom, st_numpoints ( V_Line_Geom ) - 1 );
		
		--计算第一个点与正北的夹角
		ang := degrees( st_azimuth ( s_point, e_point ) );
		
		--生成新的扩展点
		new_point := geometry ( st_project ( geography ( s_point ), V_distance, radians( ang + 180 ) ) );
		
		--投影点是二维的，转三维z值与s_point保持一致
		new_point := st_setsrid ( st_makepoint ( st_x ( new_point ), st_y ( new_point ), st_z ( s_point ) ), 4326 );
		RETURN st_addpoint ( V_Line_Geom, new_point);
		
	--两端扩展	
	ELSE 
	
		--在起点扩展
		s_point := ST_PointN ( V_Line_Geom, 1 );
		e_point := ST_PointN ( V_Line_Geom, 2 );
		
		--计算第一个点与正北的夹角
		ang := degrees( st_azimuth ( s_point, e_point ) );
		
		--生成新的扩展点
		new_point := geometry ( st_project ( geography ( s_point ), V_distance, radians( ang + 180 ) ) );
		
		--投影点是二维的，转三维z值与s_point保持一致
		new_point := st_setsrid ( st_makepoint ( st_x ( new_point ), st_y ( new_point ), st_z ( s_point ) ), 4326 );
		new_line := st_addpoint ( V_Line_Geom, new_point, 0 );

		--在终点扩展
		s_point := ST_PointN ( V_Line_Geom, st_numpoints ( V_Line_Geom ) );
		e_point := ST_PointN ( V_Line_Geom, st_numpoints ( V_Line_Geom ) - 1 );	
		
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

--等距离散
--line_GEOM 需要离散的几何线
--V_distance 离散的距离
--RETURN geometry 返回离散后的新几何
CREATE 
	OR REPLACE FUNCTION NI_Isometric_Discrete ( V_Line_Geom IN GEOMETRY, V_Distance IN FLOAT ) RETURNS geometry AS $$ DECLARE
	s_point geometry;
	e_point geometry;
	new_line geometry;
	Var_geom   geometry[] ;
	new_geom   geometry[] ;
	pt_num INT;
	new_num int;
	line_len float8;
	V_LEN float8;
BEGIN

	line_len := st_length ( geography ( V_Line_Geom ) );
	
	--如果线段长度小于离散阈值直接返回原几何
	IF line_len < V_Distance THEN
	
		RETURN V_Line_Geom;
		
	END IF;
	
	--获取link点数
	pt_num := st_Numpoints(V_Line_Geom);
	
	
	FOR i IN 1.. pt_num-1 LOOP	
		
			--添加第一个点
			IF i = 1 THEN
			  Var_geom := array_append(Var_geom,ST_PointN(V_Line_Geom,i));
			END IF;
			
			s_point := ST_PointN(V_Line_Geom,i);
			e_point := ST_PointN(V_Line_Geom,i+1);
			
			--获取两点间的距离
			V_LEN := ST_Distance ( geography ( s_point ), geography ( e_point) ) ;
			
			--当线段的长度比阈值的2倍小时平均分
			IF v_len BETWEEN V_distance AND V_distance*2 THEN
			
				--取一半
				new_line:= st_makeline(s_point, e_point);
				Var_geom := array_append(Var_geom,ST_LineInterpolatePoint(new_line,0.5));
				Var_geom := array_append(Var_geom,e_point);
				
			--当线段长度大于阈值的2倍时按阈值插入点
			ELSEIF v_len > V_distance THEN
			
				--构造新线段
				new_line:= st_makeline(s_point, e_point);
				
				--新线段在阈值范围内离散的点数
				new_num := round(v_len/V_distance);
				
				--构建离散点
				EXECUTE format('
					with RECURSIVE tab as (select i,CASE 
					WHEN i = $4 THEN		
						st_lineinterpolatepoint($1,1)
					ELSE		
						st_lineinterpolatepoint($1,i * $2 / $3)
					END pt 
				from  generate_series ( 0, $4 ) i ORDER BY i),
				res as(
				select i,pt,ARRAY[pt] geom from tab t where i = 1 UNION ALL
				select t.i,t.pt,array_append(r.geom, t.pt) geom from tab t,res r where r.i = t.i-1)
				select geom from res where i = $4
				')INTO new_geom USING new_line,V_Distance,V_LEN,new_num;
				
				Var_geom := array_cat(Var_geom,new_geom);
				
			ELSE
			
				Var_geom := array_append(Var_geom,ST_PointN(line_GEOM,i+1));
				
			END IF;


	END LOOP;

	RETURN st_makeline(Var_geom);

END;
$$ LANGUAGE plpgsql;

--判断点在线段的位置
--V_Line_GEOM 输入线几何
--V_Point_GEOM 输入点几何
--返回side标示 1 左侧 -1 右侧 0 线上
CREATE 
	OR REPLACE FUNCTION NI_Point_by_Line_Side ( V_Line_GEOM IN GEOMETRY, V_Point_GEOM IN GEOMETRY ) RETURNS INT AS $$ DECLARE
	
	s_point GEOMETRY;
	e_point GEOMETRY;
	link_ang float8;
	pt_ang float8;
	
	BEGIN
	
	--首先判断点是否落在线上
	IF st_intersects(V_Line_GEOM, V_Point_GEOM) = 't' then
		RETURN 0;
	END IF;
	
	--获取线段的起始点
	s_point := st_startpoint(V_Line_GEOM);
	e_point := st_endpoint(V_Line_GEOM);
	
	--计算线段正北的夹角
	link_ang := degrees( st_azimuth ( s_point, e_point ) );
	
	--计算点与线段的正北夹角
	pt_ang := degrees( st_azimuth ( s_point, V_Point_GEOM ) );
	
	IF link_ang <=180 THEN
	
		IF pt_ang BETWEEN link_ang AND link_ang+180 THEN
			RETURN -1;
		ELSE
			RETURN 1;
		END IF;
		
	ELSE
	
		IF pt_ang BETWEEN link_ang-180 AND link_ang THEN
			RETURN 1;
		ELSE
			RETURN -1;
		END IF;
		
	END IF;	
	
END;
$$ LANGUAGE plpgsql;

/*
--获取线段的投影点
--line_GEOM 输入线几何
--pt_geom 输入点几何
--V_distance取点阈值 0 默认点投到哪就取哪个点; >0在阈值范围内取形状点  
--返回投影点在线上的点索引位置和几何geometry_dump(索引是整数表示是线上形状点，索引是小数为新插入的点通过+-1确定在线上的索引位置)
path[1] 确定投影点起始索引位置
path[2] 确定索引的点类型 0 为形状点 1 为起点 2 为插入点 3 为终点
--with tab as(select st_makeline(st_makepoint(-1, 1), st_makepoint(-3, 3)) line,st_makepoint(-2, 2) pt)select ST_LineLocatePoint ( line, pt )pr, g.path[1] id,g.path[2] flag, st_astext(g.geom) from tab t,NI_Point_Project_line_PointDump(line,pt,0) g
*/
CREATE 
	OR REPLACE FUNCTION NI_Point_Project_line_PointDump ( V_Line_GEOM IN GEOMETRY, V_Point_GEOM IN GEOMETRY, V_Distance IN FLOAT DEFAULT 0 ) RETURNS geometry_dump AS $$ DECLARE
	
	project_point GEOMETRY;
	dump_geo geometry_dump;
	point_geo GEOMETRY;
	point_pro FLOAT8;
	point_index INTEGER;
	point_flag INTEGER;
	
	BEGIN
	
	--获取投影点在线上的百分比
	point_pro := ST_LineLocatePoint ( V_Line_GEOM, V_Point_GEOM );
	
	--获取投影点在线上的点
	project_point := ST_LineInterpolatePoint(V_Line_GEOM,point_pro);
		
	--获取点在线上的百分比范围
	EXECUTE format('
	WITH tab AS (
		SELECT G.PATH [ 1 ] ID,
			"row_number" ( ) OVER ( PARTITION BY 1 ORDER BY G.PATH [ 1 ] ) sq,
			ST_LineLocatePoint($1,G.geom) pro,
			G.geom 
		FROM
			st_dumppoints ( $1 ) AS G)
		SELECT 
		CASE 
		WHEN st_distance ( geography ( t1.geom ), geography ( $2 ) ) <= $3 THEN
			t1.sq
		WHEN st_distance ( geography ( t2.geom ), geography ( $2 ) ) <= $3 THEN
			t2.sq	
		ELSE
			t1.sq
		END ID,
		CASE 
		WHEN st_distance ( geography ( t1.geom ), geography ( $2 ) ) <= $3 THEN
			0
		WHEN st_distance ( geography ( t2.geom ), geography ( $2 ) ) <= $3 THEN
			0
		ELSE
			2
		END flag,
		CASE 
		WHEN st_distance ( geography ( t1.geom ), geography ( $2 ) ) <= $3 THEN
			t1.geom
		WHEN st_distance ( geography ( t2.geom ), geography ( $2 ) ) <= $3 THEN
			t2.geom	
		ELSE
			$2
		END geom
 FROM tab t1,tab t2 where t1.sq = t2.sq - 1 AND $4 BETWEEN t1.pro and t2.pro') INTO point_index,point_flag, point_geo USING V_Line_GEOM,project_point,V_Distance,point_pro;

	--将结果插入集合中
	dump_geo.PATH [ 1 ]:= point_index;
	
	--确认投影点是否在起点或者终点 0 为形状点 1 为起点 2 为插入点 3 为终点
	IF point_index = 1 AND point_flag = 0 THEN
		dump_geo.PATH [ 2 ]:= 1;
	elsif	point_index = st_numpoints(V_Line_GEOM) AND point_flag = 0 THEN
		dump_geo.PATH [ 2 ]:= 3;
	ELSE
		dump_geo.PATH [ 2 ]:= point_flag;
	END IF;	
	
	dump_geo.geom := point_geo;

	RETURN dump_geo;	
	
	
	END;
$$ LANGUAGE plpgsql;


--求折线上投影点位置的切线向量
--V_line_GEOM 输入线几何
--V_Point_Geom 输入点几何
--V_Distance 0 默认点投到哪就取哪个点; >0在阈值范围内取形状点  
--返回投影点切向量线几何GEOMETRY
--with tab as(select geometry(st_geogfromtext('LINESTRING Z (1 1 0,3 3 0,5 1 0)')) line,geometry(st_geogfromtext('POINT Z (3 3 0)')) pt)select st_astext(NI_Point_project_Line_Tangent(line,pt))val from tab
CREATE 
	OR REPLACE FUNCTION NI_Point_project_Line_Tangent ( V_line_GEOM IN GEOMETRY, V_Point_Geom IN GEOMETRY, V_Distance IN FLOAT DEFAULT 0 ) RETURNS GEOMETRY AS $$ DECLARE
	
	dump_geo geometry_dump;
	point_geom GEOMETRY;
	link_geom GEOMETRY;
	s_point_geom GEOMETRY;
	e_point_geom GEOMETRY;
	point_index INTEGER;
	point_flag INTEGER;
	point_side INTEGER;
	point_dis float8;
	
	BEGIN
	
	--获取线上的投影点
	dump_geo := NI_Point_Project_line_PointDump(V_line_GEOM,V_Point_Geom,V_Distance);
	
	--获取投影点的相关信息
	point_geom := st_setsrid(dump_geo.geom,4326);
	point_index :=dump_geo.PATH [ 1 ];
	point_flag :=dump_geo.PATH [ 2 ];
	
	--情况1 投影点在起点直接返回第1、2点构成的线段
	IF point_flag = 1 THEN
		RETURN st_setsrid(st_makeline(st_pointn(V_line_GEOM, 1), st_pointn(V_line_GEOM, 2)),4326);
	END IF;
	
	--情况2 投影点在终点直接返回最后两个点构成的线段
	IF point_flag = 3 THEN
		RETURN st_setsrid(st_makeline(st_pointn(V_line_GEOM, point_index-1), st_pointn(V_line_GEOM, point_index)),4326);
	END IF;
	
	--情况3 投影点在形状点上
	IF point_flag = 0 THEN
		
		--构建投影点的切向量
		link_geom := st_setsrid(st_makeline(st_pointn(V_line_GEOM, point_index-1), st_pointn(V_line_GEOM, point_index+1)),4326);
		
		--将经纬度坐标转成平面坐标
		link_geom := st_transform(link_geom, 2249);
		point_geom := st_transform(point_geom,2249);
		
		--获取投影点与切线的距离
		point_dis := st_distance(link_geom,point_geom);
		
		--判断投影点与切线的位置关系(side标示 1 左侧 -1 右侧 0 线上)
		point_side := NI_Point_by_Line_Side(link_geom,point_geom);
		
		IF point_side = 1 THEN
			
			--进行左平移
			RETURN st_transform(st_offsetcurve(link_geom, point_dis, 'quad_segs=4 join=round'),4326);			 
			
		elsif point_side = -1 then		
			
			--切线右平移
			RETURN st_transform(st_offsetcurve(link_geom, -point_dis, 'quad_segs=4 join=round'),4326);		
		
			
		ELSE
		
			RETURN st_transform(link_geom,4326);
			
		END IF;
	
		
	END IF;
	
	--情况4 投影点为插入点直接取相邻两点
	IF point_flag = 2 THEN
		RETURN st_setsrid(st_makeline(st_pointn(V_line_GEOM, point_index), st_pointn(V_line_GEOM, point_index+1)),4326);	
	END IF;

	
	END;
$$ LANGUAGE plpgsql;


/*
--获取线段的投影点在线上的正北夹角
--line_GEOM 输入线几何
--V_Point_GEOM 输入点几何
--返回投影点在线上的角度
--with tab as(select st_makeline(st_makepoint(-1, 1), st_makepoint(-3, 3)) line,st_makepoint(-2, 2) pt)select ST_LineLocatePoint ( line, pt )pr, g.path[1] id,g.path[2] flag, st_astext(g.geom) from tab t,NI_Point_Project_line_PointDump(line,pt,0) g
*/
CREATE 
	OR REPLACE FUNCTION NI_Point_Project_line_Ang ( V_Line_GEOM IN GEOMETRY, V_Point_GEOM IN GEOMETRY) RETURNS FLOAT AS $$ DECLARE
	
	project_point GEOMETRY;
	dump_geo geometry_dump;
	point_geo GEOMETRY;
	point_pro FLOAT8;
	point_ang FLOAT8;
	
	BEGIN
	
	--获取投影点在线上的百分比
	point_pro := ST_LineLocatePoint ( V_Line_GEOM, V_Point_GEOM );
	
	--获取投影点在线上的点
	project_point := ST_LineInterpolatePoint(V_Line_GEOM,point_pro);
		
	--获取点在线上的百分比范围
	EXECUTE format('
	WITH tab AS (
		SELECT G.PATH [ 1 ] ID,
			row_number ( ) OVER ( PARTITION BY 1 ORDER BY G.PATH [ 1 ] ) sq,
			ST_LineLocatePoint($1,G.geom) pro,
			G.geom 
		FROM
			st_dumppoints ( $1 ) AS G)
		SELECT 
		degrees( st_azimuth ( t1.geom, t2.geom ) ) ang		
 FROM tab t1,tab t2 where t1.sq = t2.sq - 1 AND $2 BETWEEN t1.pro and t2.pro') INTO point_ang USING V_Line_GEOM,point_pro;

	RETURN point_ang;	
	
	
	END;
$$ LANGUAGE plpgsql;




--在起点、中点、终点生成指定长度的垂线集合
--V_GEOM 需要生成垂线的几何
--V_distance 垂线的长度
--V_flag 基于形状点扩展垂线的状态 0 左右两边同时扩展 1 右边扩展 -1 左边扩展
--返回起点终点的垂线集合
--select link_pid,g.path[1] id,g.geom from had_link,NI_Line_S_Point_E_Vertical(geometry,10,-1) g 
CREATE 
	OR REPLACE FUNCTION NI_Line_S_Point_E_Vertical ( V_Line_Geom IN GEOMETRY, V_Distance IN FLOAT, V_flag IN FLOAT DEFAULT 0 ) RETURNS SETOF geometry_dump AS $$ DECLARE
	s_point geometry;
	m_point geometry;
	e_point geometry;
	s_vertical_point geometry;
	e_vertical_point geometry;
	line_geo geometry;
	split_geo geometry;
	tangent_geo geometry;
	ang float8;
	point_num INT;
	dump_geo geometry_dump;
BEGIN


	--获取点数
	point_num := st_Numpoints ( V_Line_Geom );
	
	IF point_num < 2 OR V_Line_Geom IS NULL THEN
		RETURN;
	END IF;
	
	--处理起点
	--*****************************
	
	line_geo:=NI_Line_StartPoint_Vertical(V_Line_Geom, V_Distance ,V_flag);

	dump_geo.PATH [ 1 ]:= 1;
	dump_geo.geom := line_geo;
			
	return next dump_geo;
	--*****************************	
	
	--处理中心点
	--*****************************
	split_geo := st_linesubstring(V_Line_Geom, 0.0, 0.5);
	line_geo:=NI_Line_EndPoint_Vertical(split_geo, V_Distance ,V_flag);
	dump_geo.PATH [ 1 ]:= 2;
	dump_geo.geom := line_geo;
		
	return next dump_geo; 
	--****************************


	--处理最后点
	--*****************************
		
	line_geo:=NI_Line_EndPoint_Vertical(V_Line_Geom, V_Distance ,V_flag);
	
	dump_geo.PATH [ 1 ]:= 3;
	dump_geo.geom := line_geo;
		
	return next dump_geo; 
	
	--******************************
	
	RETURN;

END;
$$ LANGUAGE plpgsql;



--判断两条线段的画线方向是否相同
--V_Line1_Geom 目标线段
--V_Line2_Geom 判断线段
--返回判断值 0 方向不同  1 方向相同
--select NI_line_direction_if_same(link1,link2) 
CREATE 
	OR REPLACE FUNCTION NI_line_direction_if_same ( V_Line1_Geom IN GEOMETRY, V_Line2_Geom IN GEOMETRY ) RETURNS INTEGER AS $$ DECLARE
	s_offset1 FLOAT;
	e_offset1 FLOAT;
	s_offset2 FLOAT;
	e_offset2 FLOAT;
BEGIN
	
	s_offset1 := st_linelocatepoint(V_Line2_Geom, st_startpoint(V_Line1_Geom));
	e_offset1 := st_linelocatepoint(V_Line2_Geom, st_endpoint(V_Line1_Geom));
	
	s_offset2 := st_linelocatepoint(V_Line1_Geom, st_startpoint(V_Line2_Geom));
	e_offset2 := st_linelocatepoint(V_Line1_Geom, st_endpoint(V_Line2_Geom));
	
	IF  s_offset1 <> e_offset1 AND s_offset1 < e_offset1 THEN		
		RETURN 1;
	elsif  s_offset1 = e_offset1 AND ((s_offset1 = 0 AND s_offset2 = 1) OR (s_offset1 = 1 AND s_offset2 = 0)) THEN
		RETURN 1;
	ELSE
		RETURN 0;
	END IF;

END;
$$ LANGUAGE plpgsql;



--获取一条线段在另一条线段的相交部分的长度
--V_Line1_Geom 目标线段
--V_Line2_Geom 判断线段
--返回判断线段相交部分的几何
--select NI_line_direction_if_same(link1,link2) 
CREATE 
	OR REPLACE FUNCTION NI_line_intersection_len ( V_Line1_Geom IN GEOMETRY, V_Line2_Geom IN GEOMETRY ) RETURNS FLOAT AS $$ DECLARE
	
	s_pro FLOAT;
	e_pro FLOAT;

BEGIN
	
	s_pro := st_linelocatepoint(V_Line2_Geom, st_startpoint(V_Line1_Geom));
	e_pro := st_linelocatepoint(V_Line2_Geom, st_endpoint(V_Line1_Geom));
	
	IF s_pro > e_pro THEN		
		RETURN 0;
	ELSE
		RETURN st_length(geography(st_linesubstring(V_Line2_Geom, s_pro, e_pro)));
	END IF;

END;
$$ LANGUAGE plpgsql;
