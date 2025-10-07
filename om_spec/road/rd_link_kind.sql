
/*
--基于线段打断
--v_split_line 打断线
--v_line 被打断线
--v_link_pid 被打断线pid
--返回打断线历史pid和新生产pid
--
*/

create or replace FUNCTION SPLIT_RD_LINK_KIND_BY_LINE(v_split_line in geometry,v_line  in geometry, v_link_pid in int8) returns split_rd_link_result as $$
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
--v_split_result 打rd_link的结果集
--返回打断状态 0 失败 1 成功
--
*/

create or replace FUNCTION SPLIT_RD_LINK_KIND(v_split_result in split_rd_link_result) returns int as $$
declare  
  

	pt_offset float;
	new_row_id int8;
	old_row_id int8;
	split_type int;
 
  begin  
	
--查询rd_link打断点是否需要打断rd_link_kind几何
	EXECUTE format('select k.row_id,ST_LineLocatePoint((geometry(k.geometry), $2) pt_offset from rd_link_kind k where k.link_pid = $1 and ST_LineLocatePoint(geometry(k.geometry),$2) > 0 and ST_LineLocatePoint(geometry(k.geometry),$2) < 1')INTO old_row_id,pt_offset USING v_split_result.old_link_pid,v_split_result.new_node_geom;

	if pt_offset > 0 and pt_offset < 1 then
	
		--获取新PID	
		new_row_id := next_id();	
		
		--打断几何
		split_type:= split_geom_by_rowid('rd_link_kind',pt_offset,v_split_result.new_node_geom,old_row_id,new_row_id);	
		
	end if;

	--更新打断后rd_link的与rd_link_kind的对应关系
	EXECUTE format('WITH tab AS (
		SELECT
			row_id 
		FROM
			rd_link_kind T 
		WHERE
			T.link_pid = $1 
			AND ST_LineLocatePoint ( $2, st_endpoint ( geometry ( T.geometry ) ) ) > round( $3 :: NUMERIC, 3 ) 
		) UPDATE rd_link_kind r 
		SET link_pid = $4 
	FROM
		tab T 
	WHERE
		T.row_id = r.row_id') USING v_split_result.old_link_pid,v_split_result.old_line_geom,v_split_result.new_node_offset,v_split_result.new_link_pid;

	
	RETURN 1;
	
	end;
$$ language plpgsql;