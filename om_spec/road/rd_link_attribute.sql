
/*
--拆分道路属性
--v_old_link_pid 原始rd_link的道路属性pid
--v_new_link_pid 新增rd_link的道路属性pid
--返回值为 0 拆分属性失败(原始id没有道路属性记录) 1 拆分成功（拷贝原始道路属性记录）
--
*/

create or replace FUNCTION SPLIT_RD_LINK_ATTRIBUTE(v_old_link_pid in int8, v_new_link_pid in int8) returns int as $$
declare    

 new_row_id int8;
 str_sql TEXT;
 old_row_id int8;

 
  begin  	
	
	--判断记录是否存在
	EXECUTE format('select row_id from rd_link_attribute where link_pid = $1')INTO old_row_id USING v_old_link_pid;

--判断是否存在历史的道路属性
	if old_row_id is NULL THEN
		RETURN 0;
	end if;
	
	--获取新link_pid
	new_row_id := next_id();
	
	--获取新增插入语句
	str_sql:= get_insert_sql_by_keyid('rd_link_attribute','link_pid',v_old_link_pid,v_new_link_pid,new_row_id);

--插入打断后的新记录
	EXECUTE str_sql;
	
	RETURN 1;
	
	end;
$$ language plpgsql;