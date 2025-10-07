
/*
--基于主键获取新增记录sql语句
--v_tab_name 需要新增记录的表名
--v_key_field_name 需要处理表的主键字段名
--v_old_key_field_value 打断记录主键字段原值
--v_new_key_field_value 新增记录主键字段值
--v_row_id_value row_id新值
*/

create or replace FUNCTION get_insert_sql_by_keyid(v_tab_name in TEXT,v_key_field_name  in TEXT, v_old_key_field_value in int8,v_new_key_field_value in int8,v_row_id_value in int8) returns TEXT as $$
declare  
  
 str_sql TEXT;
 
  begin  

	
--生成插入语句
	WITH tab1 AS (
		SELECT TABLE_NAME
			,
			string_agg ( COLUMN_NAME, ',' ORDER BY ordinal_position ) file_str 
		FROM
			information_schema.COLUMNS C 
		WHERE
			C.TABLE_NAME = v_tab_name
			AND C.table_schema = CURRENT_SCHEMA ( ) 
		GROUP BY
		TABLE_NAME 
		)SELECT
		'INSERT INTO ' || t1.TABLE_NAME || ' SELECT ' || t1.file_str || ' FROM ' || t1.TABLE_NAME || ' WHERE '|| v_key_field_name ||' = '||v_old_key_field_value||'' into  str_sql 
	FROM
		tab1 t1;		
	
		
--更新pid
	if strpos(str_sql, ' '||v_key_field_name||',') > 0 then
		str_sql := REPLACE(str_sql,' '||v_key_field_name||',',' '||v_new_key_field_value::TEXT ||' '||v_key_field_name||',');
	ELSE		str_sql := REPLACE(str_sql,','||v_key_field_name||',',','||v_new_key_field_value::TEXT ||' '||v_key_field_name||',');
	end if;

--更新row_id
	str_sql := REPLACE(str_sql,',row_id,',','||v_row_id_value::TEXT|| ' row_id,');	

	
	RETURN str_sql;
	
	end;
$$ language plpgsql;




/*
--根据row_id获取新增记录处理函数
--v_tab_name 需要新增记录的表名
--v_offset 打断点在原始线上的百分比
--v_split_node 打断点
--v_old_row_id row_id原值
--v_new_row_id row_id新值
*/

create or replace FUNCTION split_geom_by_rowid(v_tab_name in TEXT,v_offset in float,v_split_node in geometry,v_old_row_id in int8,v_new_row_id in int8) returns int as $$
declare  
  
 str_sql TEXT;
 
  begin  

	
--生成插入语句
	WITH tab1 AS (
		SELECT TABLE_NAME
			,
			string_agg ( COLUMN_NAME, ',' ORDER BY ordinal_position ) file_str 
		FROM
			information_schema.COLUMNS C 
		WHERE
			C.TABLE_NAME = v_tab_name
			AND C.table_schema = CURRENT_SCHEMA ( ) 
		GROUP BY
		TABLE_NAME 
		)SELECT
		'INSERT INTO ' || t1.TABLE_NAME || ' SELECT ' || t1.file_str || ' FROM ' || t1.TABLE_NAME || ' WHERE  row_id = '||v_old_row_id||'' into  str_sql 
	FROM
		tab1 t1;		


--更新row_id
	str_sql := REPLACE(str_sql,',row_id,',','||v_new_row_id::TEXT|| ' row_id,');	
	
	--插入打断后的新记录
	EXECUTE str_sql;
		
	--更新原始记录的几何
	EXECUTE format('UPDATE %I t set geometry = st_setsrid(geography(st_setpoint(ST_LineSubstring(geometry(geometry),0,$1), -1, $2)), 4326) where row_id = $3',v_tab_name) USING v_offset,v_split_node,v_old_row_id;	
	
	--更新新记录的几何
	EXECUTE format('UPDATE %I t set geometry = st_setsrid(geography(st_setpoint(ST_LineSubstring(geometry(geometry),$1,1), 0 , $2)), 4326) where row_id = $3',v_tab_name) USING v_offset,v_split_node,v_new_row_id;	

	
	RETURN 1;
	
	end;
$$ language plpgsql;



/*
--根据row_id打断与rd_link相关的子表几何
--v_tab_name 需要新增记录的表名
--v_conn_field_name 与rd_link关联的字段名
--v_split_result 道路打断的结果集
--返回新生成的row_id
*/

create or replace FUNCTION split_road_conn_geom_by_rowid(v_tab_name in TEXT,v_conn_field_name in TEXT,v_split_result in split_rd_link_result) returns int8 as $$
declare  
  
	str_sql TEXT;
	pt_offset float;
	new_row_id int8;
	old_row_id int8;
	split_type int;
 
  begin  
	
--查询rd_link打断点是否需要打断rd_link_kind几何
	EXECUTE format('select t.row_id,ST_LineLocatePoint(geometry(t.geometry), $2) pt_offset from %I t where t.%I = $1 and ST_LineLocatePoint(geometry(t.geometry),$2) > 0 and ST_LineLocatePoint(geometry(t.geometry),$2) < 1',v_tab_name,v_conn_field_name)INTO old_row_id,pt_offset USING v_split_result.old_link_pid,v_split_result.new_node_geom;


	if pt_offset > 0 and pt_offset < 1 then
	
		--获取新PID	
		new_row_id := next_id();
	
	--生成插入语句
		WITH tab1 AS (
			SELECT TABLE_NAME
				,
				string_agg ( COLUMN_NAME, ',' ORDER BY ordinal_position ) file_str 
			FROM
				information_schema.COLUMNS C 
			WHERE
				C.TABLE_NAME = v_tab_name
				AND C.table_schema = CURRENT_SCHEMA ( ) 
			GROUP BY
			TABLE_NAME 
			)SELECT
			'INSERT INTO ' || t1.TABLE_NAME || ' SELECT ' || t1.file_str || ' FROM ' || t1.TABLE_NAME || ' WHERE  row_id = '||old_row_id||'' into  str_sql 
		FROM
			tab1 t1;		


	--更新row_id
		str_sql := REPLACE(str_sql,',row_id,',','||new_row_id::TEXT|| ' row_id,');	
		
		--插入打断后的新记录
		EXECUTE str_sql;
			
		--更新原始记录的几何
		EXECUTE format('UPDATE %I t set geometry = st_setsrid(geography(st_setpoint(ST_LineSubstring(geometry(geometry),0,$1), -1, $2)), 4326) where row_id = $3',v_tab_name) USING pt_offset,v_split_result.new_node_geom,new_row_id;	
		
		--更新新记录的几何
		EXECUTE format('UPDATE %I t set geometry = st_setsrid(geography(st_setpoint(ST_LineSubstring(geometry(geometry),$1,1), 0 , $2)), 4326) where row_id = $3',v_tab_name) USING pt_offset,v_split_result.new_node_geom,old_row_id;	

	end if;
	
	--更新打断后rd_link的与rd_link_kind的对应关系
	EXECUTE format('WITH tab AS (
		SELECT
			row_id 
		FROM
			%I T 
		WHERE
			T.%I = $1 
			AND round(ST_LineLocatePoint ( $2, st_endpoint ( geometry ( T.geometry ) ) ):: NUMERIC, 3 ) <  $3  
		) UPDATE %I r 
		SET %I = $4 
	FROM
		tab T 
	WHERE
		T.row_id = r.row_id',v_tab_name,v_conn_field_name,v_tab_name,v_conn_field_name) USING v_split_result.old_link_pid,v_split_result.old_line_geom,v_split_result.new_node_offset,v_split_result.new_link_pid;
	
	RETURN new_row_id;
	
	end;
$$ language plpgsql;



/*
--根据节点维护线几何的起始点几何
--v_link_geom 需要维护的link几何
--v_point_geom 用于更新的节点几何
--update_flag 确定是更新起点还是终点 0 是更新起点 -1 是更新终点
*/

create or replace FUNCTION UPDATE_line_geom_topo_by_node(v_link_geom in geometry,v_point_geom in geometry,update_flag in INTEGER ) returns geometry as $$
declare  
 
  begin  
	
	RETURN st_setsrid(st_setpoint(v_link_geom, update_flag , v_point_geom), 4326);
	
	end;
$$ language plpgsql;


/*
--根据节点维护线几何的起始点几何
--v_link_geom 需要维护的link几何
--v_point_geom 用于更新的节点几何
--update_flag 确定是更新起点还是终点 0 是更新起点 -1 是更新终点
*/

create or replace FUNCTION UPDATE_line_geog_topo_by_node(v_link_geom in geography,v_point_geom in geography,update_flag in INTEGER ) returns geography as $$
declare  
 
  begin  
	
	RETURN st_setsrid(geography(st_setpoint(geometry(v_link_geom), update_flag , v_point_geom)), 4326);
	
	end;
$$ language plpgsql;



--