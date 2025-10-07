--定义返回4个值数据类型
DROP TYPE IF EXISTS split_rd_link_result CASCADE;
CREATE TYPE split_rd_link_result AS(
	old_link_pid int8, 	-- 原始pid
	new_link_pid int8, 	-- 新生成的pid	
	new_node_pid int8,	-- 新生成的节点pid
	new_node_offset float,	-- 打断点在整线的百分比
	new_node_geom geometry, --新生成的节点几何
	old_line_geom geometry	--原始rd_link几何
);
