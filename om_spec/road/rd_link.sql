
/*
--基于线段打断
--v_split_line 打断线
--v_line 被打断线
--v_link_pid 被打断线pid
--返回打断线历史pid和新生产pid
--
*/

create or replace FUNCTION SPLIT_RD_LINK_BY_LINE(v_split_line in geometry,v_line  in geometry, v_link_pid in int8) returns split_rd_link_result as $$
declare  
  
 split_pt geometry;
 splitpid  split_rd_link_result;
 
  begin  

	--获取打断线与被打断线的相交点
	split_pt := ST_Intersection(v_line, v_split_line);
	
	splitpid := SPLIT_RD_LINK_BY_NODE(split_pt,v_line,v_link_pid);
	
	RETURN splitpid;
	
	end;
$$ language plpgsql;



/*
--基于点打断
--v_split_node 打断线
--v_line 被打断线
--v_link_pid 被打断线pid
--返回打断线历史pid和新生产pid
--
*/

create or replace FUNCTION SPLIT_RD_LINK_BY_NODE(v_split_node in geometry,v_line  in geometry, v_link_pid in int8) returns split_rd_link_result as $$
declare  
  
 split_pt geometry;
 pt_offset float;
 new_link_pid int8;
 new_node_pid int8;
 new_row_id int8;
 str_sql TEXT;
 old_row_id int8;
 tab_name TEXT; 
 field_name TEXT;
 splitpid  split_rd_link_result;
 
  begin  
 
	
	--打断表
	tab_name := 'rd_link';
	field_name := 'link_pid';
	
	splitpid.old_link_pid := v_link_pid;
	splitpid.old_line_geom := v_line;

	--获取打断线与被打断线的相交点
	split_pt := v_split_node;
	--判断返回相交点类型
	if GeometryType(split_pt) = 'POINT' then
		pt_offset := ST_LineLocatePoint(v_line, split_pt);
		split_pt := st_round_geom(split_pt,8,3);
	ELSE	
		RETURN splitpid;
	end if;	
	
--获取新PID	
	new_link_pid := next_id();
	new_row_id := next_id();
	new_node_pid := next_id();
	
	splitpid.new_link_pid := new_link_pid;
	splitpid.new_node_pid := new_node_pid;
	splitpid.new_node_offset := pt_offset;
	splitpid.new_node_geom := geography(split_pt);
	
	--获取新增插入语句
	str_sql:= get_insert_sql_by_keyid(tab_name,field_name,v_link_pid,new_link_pid,new_row_id);

	--插入打断后的新记录
	EXECUTE str_sql;
	
--更新原始记录的几何
	EXECUTE format('UPDATE rd_link t set geometry = st_setsrid(geography(st_setpoint(ST_LineSubstring(geometry(geometry),0,$1), -1, $2)), 4326),e_node_pid = $3  where link_pid = $4') USING pt_offset,split_pt,new_node_pid,new_link_pid;	
	
--更新新记录的几何
	EXECUTE format('UPDATE rd_link t set geometry = st_setsrid(geography(st_setpoint(ST_LineSubstring(geometry(geometry),$1,1), 0 , $2)), 4326),s_node_pid = $3  where link_pid = $4') USING pt_offset,split_pt,new_node_pid,v_link_pid;	

	
	RETURN splitpid;
	
	end;
$$ language plpgsql;