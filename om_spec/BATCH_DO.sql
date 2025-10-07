--批处理入口函数
CREATE 
	OR REPLACE PROCEDURE MAIN_PROCESS () AS $$ DECLARE

split_result split_rd_link_result;

link_pid int8;
pt_geom geometry;
line_geom geometry;

split_type int;

new_row_id int8;

BEGIN

	CALL get_workerid();

	--获取打断车道
	EXECUTE format('select link_pid,st_pointn(geometry(geometry), 50) pt_geom,geometry(geometry) geom from rd_link r where r.link_pid = 84207785130269654')INTO link_pid,pt_geom,line_geom;


	--打断车道
	split_result := SPLIT_RD_LINK_BY_NODE(pt_geom,line_geom, link_pid);
	RAISE NOTICE 'BATCH STEP 1 %',split_result;
	
	--拆分属性
	split_type := SPLIT_RD_LINK_ATTRIBUTE(split_result.old_link_pid,split_result.new_link_pid);
	RAISE NOTICE 'BATCH STEP 2 %',split_type;
	
	--打断道路种别
	new_row_id := split_road_conn_geom_by_rowid('rd_link_kind','link_pid',split_result);
	RAISE NOTICE 'BATCH STEP 3 %',new_row_id;

	--打断道路方向
	new_row_id := split_road_conn_geom_by_rowid('rd_link_direct','link_pid',split_result);
	RAISE NOTICE 'BATCH STEP 4 %',new_row_id;
	
	perform reset_workerid();	
	
END;
$$ LANGUAGE plpgsql;