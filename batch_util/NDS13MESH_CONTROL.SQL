
--通过指定表名提取图幅列表，并基于这些列表创建相关的图幅几何和信息
--v_schema   		提取图幅列表的schema名称（该表一定要有mesh字段）
--v_tab_name 		提取图幅列表的表名
--v_mesh_tab_name	新生成的图幅列表几何和相关信息的表名
--返回新创建的图幅表名
CREATE 
	OR REPLACE FUNCTION CreatMeshGeom ( v_schema in TEXT,v_tab_name TEXT, v_mesh_tab_name in TEXT DEFAULT 'om_mesh_list' ) RETURNS TEXT AS $$ DECLARE
	v_sql TEXT;
BEGIN


--先删除已有的图幅列表，再重新创建图幅列表
	EXECUTE format('DROP TABLE IF EXISTS %I',v_mesh_tab_name);
	EXECUTE format('CREATE TABLE %I AS 
	WITH tab AS ( SELECT mesh FROM %I.%I GROUP BY mesh ) SELECT M
	.ID :: TEXT mesh,
	M.LEVEL level_num,
	M.iscrosszone is_cross_zone,
	0 is_null,
	M.zoneid zone_no,
	M.centryMeridian centry_Meridian,
	M.minlongitude min_longitude,
	M.minlatitude min_latitude,
	M.maxlongitude max_longitude,
	M.maxlatitude max_latitude,
	st_setsrid ( st_makeline ( M.bounds ), 4326 ) line_geom,
	st_setsrid ( st_makepolygon ( st_makeline ( M.bounds ) ), 4326 ) polygon_geom 
	FROM
		tab h,
		GetMeshInfo ( h.mesh :: int8 ) AS M',v_mesh_tab_name,v_schema,v_tab_name);
		
	--创建图幅索引和几何索引
	EXECUTE format('CREATE INDEX idx_%I_mesh on %I USING BTREE(mesh)',v_mesh_tab_name,v_mesh_tab_name);
	EXECUTE format('CREATE INDEX idx_%I_line on %I USING GIST(line_geom)',v_mesh_tab_name,v_mesh_tab_name);
	EXECUTE format('CREATE INDEX idx_%I_polygon on %I USING GIST(polygon_geom)',v_mesh_tab_name,v_mesh_tab_name);
	--统计收集
	EXECUTE format('analyze %I',v_mesh_tab_name);
	
	RETURN v_mesh_tab_name;
 
		
END;
$$ LANGUAGE plpgsql;		


--指定图幅列表括圈指定圈数
--v_mesh_tab 已有含图幅几何的表
--v_mesh_list 输入需要括圈的图幅列表（格式： 20080795,19878123）
--v_leve 需要括圈的圈数
--返回图幅列表和对应的括圈标示
--select mesh, leve_id from GetMeshExpand('om_mesh_list','20080795,19878123',2)
CREATE 
	OR REPLACE FUNCTION GetMeshExpand (v_mesh_tab TEXT, v_mesh_list TEXT, v_leve INT ) RETURNS TABLE ( mesh TEXT, leve_id INT ) AS $$ DECLARE
	v_sql TEXT;
BEGIN

	--将图幅列表进行变换
	v_mesh_list := ''''||REPLACE(v_mesh_list, ',',''',''')||'''';
	
	--构造查询语句
	v_sql := 'WITH RECURSIVE tab AS (
		SELECT
			mesh,
			0 leve_id,
			line_geom 
		FROM
			'||v_mesh_tab||' 
		WHERE
			mesh IN ( '||v_mesh_list||' ) UNION
		SELECT M
			.mesh,
			T.leve_id + 1 leve_id,
			M.line_geom 
		FROM
			tab T,
			om_mesh_list M 
		WHERE
			T.mesh <> M.mesh 
			AND st_intersects ( T.line_geom, M.line_geom ) = ''t'' 
			AND T.leve_id < '||v_leve||' 
		) SELECT
		mesh,
		leve_id 
	FROM
		( SELECT mesh, leve_id, ROW_NUMBER ( ) OVER ( PARTITION BY mesh ORDER BY leve_id ) seq FROM tab ) T 
	WHERE
		seq = 1 
	ORDER BY
		leve_id';	

	RETURN QUERY EXECUTE v_sql ;	 

END;
$$ LANGUAGE plpgsql;
