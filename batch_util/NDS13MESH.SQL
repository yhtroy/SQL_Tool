--定义返回2个值数据类型
DROP TYPE IF EXISTS return2float8 CASCADE;
CREATE TYPE return2float8 AS(
	v1 float8, -- 返回值1
	v2 float8 -- 返回值2
);


--定义九宫格mesh的位置关系
DROP TYPE IF EXISTS mesh_topo CASCADE;
CREATE TYPE mesh_topo AS(
	key text, -- 图幅的位置描述
	mesh float8 -- 图幅号
);

DROP TYPE IF EXISTS MeshInfo CASCADE;
CREATE TYPE MeshInfo AS(	

	--平面坐标不是一个矩形，所以需要记录多个点的坐标
	Bounds geometry[],
	--当前图幅等级
	Level int4 , 
	--图幅ID号
	ID int8,	
				
	--经纬度度带信息
	IsCrossZone boolean, -- 是否跨带
	ZoneID int8, -- 带号
	centryMeridian float8,--中央子午线	
	MinLongitude float8, -- 最小经度值
	MaxLongitude float8, -- 最大经度值
	MinLatitude float8, -- 最小纬度值
	MaxLatitude float8 -- 最大纬度值
);


-- 不考虑跨带，计算标准图幅ID号
CREATE OR REPLACE FUNCTION GetMeshID ( dLongitude float8,dLatitude float8 ) RETURNS int8 AS $$ DECLARE

	NUMERIC_ACCURACY float8 :=0.0000000001;--小数点精度，暂定小数点后10位;
	InvalidMeshID int8 := -1; --非法NDS图幅号
	dwCode int4 := 0; -- 返回值，NDS Level13 编码
	nLevel int4 := 13; -- 固定的等级，就是13等级

	dMinX float8 := 0.0;
	dMaxX float8 := 0.0;

	dMinY float8 := -90.0;
	dMaxY float8 := 90.0;
	
	nTiles int8;
	dLongitudeInterval float8;
	dLatitudeInterval float8;
	dLongitudeMiddle float8;
	dLatitudeMiddle float8;
	dwLevelSubCode int4;
	i int;

	
BEGIN
	-- 判断是否在全球经纬度范围之内，如果不在合法范围内，则返回非法图幅号
	if (dLongitude > 180.0 or
		dLongitude < -180.0 or
		dLatitude > 90.0 or
		dLatitude < -90.0) then
	
		return InvalidMeshID;
		
	end if;



	-- 在NDS的编码计算中，Level 0, Level 1 稍微有些许差异，需要单独处理，Level 2以后规律很明显，可以循环处理

	--//////////////////////////////////////////////////////////////////////////
	--// 先处理0级编码
	--// 先判断是在西半球，还是在东半球，Level 0级，西半球编码为1，东半球编码为0
	--// 0 级编码
	if (dLongitude > 0 or abs(dLongitude) < NUMERIC_ACCURACY) then
	
		dMinX := 0.0;			-- 东半球范围
		dMaxX := 180.0;		-- 东半球范围
	
	else
	
		dMinX := -180;			-- 西半球
		dMaxX := 0;				-- 西半球

		dwCode := 1 << (2 * nLevel);		-- 将Level0的编码 1 写入到图幅号中
	end if;

	-- 再处理一下1级编码

	-- 循环迭代，一直到nLevel等级，目前nLevel固定为13

	for i in 1 .. nLevel Loop
	
		-- 通过等级，计算当前等级下，判断半球被切分了多少次，2^n
		nTiles = 1 << i;

		-- 当前等级的经纬度间隔数		
		dLongitudeInterval := 180.0 / nTiles;
		dLatitudeInterval := 180.0 / nTiles;

		dLongitudeMiddle := dMinX + dLongitudeInterval;
		dLatitudeMiddle := dMinY + dLatitudeInterval;

		dwLevelSubCode := 0;

		if (i % 2 = 0 or i > 2) then -- 偶数
		
			-- 从下往上，从左往右

			if (dLongitude > dLongitudeMiddle or abs(dLongitude - dLongitudeMiddle)<NUMERIC_ACCURACY) then
			
				dMinX := dLongitudeMiddle;

				if (dLatitude > dLatitudeMiddle or abs(dLatitude - dLatitudeMiddle) < NUMERIC_ACCURACY) then
				
					-- 11						
					dMinY := dLatitudeMiddle;
					dwLevelSubCode := 3; --11
				
				else
				
					-- 01
					dMaxY := dLatitudeMiddle;
					dwLevelSubCode := 1; --01
				
				end if;
			
			else
			
				dMaxX := dLongitudeMiddle;

				if (dLatitude > dLatitudeMiddle or abs(dLatitude - dLatitudeMiddle) < NUMERIC_ACCURACY) then
				
					-- 10						
					dMinY := dLatitudeMiddle;
					dwLevelSubCode := 2; --10
				
				else
				
					-- 00
					dMaxY := dLatitudeMiddle;
					dwLevelSubCode := 0;
				end if;
			end if;

		
		else -- 奇数
		
			-- 从上往下，从左往右
			if (dLongitude > dLongitudeMiddle or abs(dLongitude - dLongitudeMiddle)<NUMERIC_ACCURACY) then
			
				dMinX := dLongitudeMiddle;

				if (dLatitude > dLatitudeMiddle or abs(dLatitude - dLatitudeMiddle) < NUMERIC_ACCURACY) then
				
					-- 01
					dMinY := dLatitudeMiddle;
					dwLevelSubCode := 1;
				
				else
				
					-- 11
					dMaxY := dLatitudeMiddle;
					dwLevelSubCode := 3;
				end if;
			
			else
			
				dMaxX := dLongitudeMiddle;

				if (dLatitude > dLatitudeMiddle or abs(dLatitude - dLatitudeMiddle) < NUMERIC_ACCURACY) then
				
					-- 00
					dMinY := dLatitudeMiddle;
					dwLevelSubCode := 0;
				
				else
				
					-- 10
					dMaxY := dLatitudeMiddle;
					dwLevelSubCode := 2;
				end if;
			end if;
		end if;

		-- 更新dwCode
		dwCode := dwCode | (dwLevelSubCode << ((nLevel - i) * 2));
		
	end loop;

	return dwCode;
	
end;
$$ language plpgsql;

/*
获取图幅的相关信息
CREATE TABLE om_mesh_list as
SELECT M
	.ID :: TEXT mesh,
	M.Level level_num,
	M.iscrosszone is_cross_zone,
	0 is_null,
	M.zoneid zone_no,
	M.minlongitude min_longitude,
	M.minlatitude min_latitude,
	M.maxlongitude max_longitude,
	M.maxlatitude max_latitude,
	st_setsrid ( st_makeline ( M.bounds ), 4326 ) line_geom,
	st_setsrid ( st_makepolygon ( st_makeline ( M.bounds ) ), 4326 ) polygon_geom 
FROM
	hdlite.had_mesh h,
	GetMeshInfo ( h.mesh :: INTEGER ) AS M
*/

CREATE OR REPLACE FUNCTION GetMeshInfo ( nMeshID int8 ) RETURNS MeshInfo AS $$ DECLARE

	--不考虑跨带，根据图幅ID号获取标准图幅的经纬度信息
	g_arrMashs int8 [] := array [ 67108864, 50331648, 12582912, 3145728, 786432, 196608, 49152, 12288, 3072, 768, 192, 48, 12, 3];
	
	meshInfo MeshInfo;
	nSubCode int8;
	i int;
	nMinZoneID int8;
	nMaxZoneID int8;
	dMinZoneMinX int8;
	dMinZoneMaxX int8;
	dMeshMinX int8;
	dMeshMaxX int8;
	dMeshCentralX float8;
	v return2float8;
	
BEGIN	

	meshInfo.Level = 13;
	meshInfo.ID = nMeshID;

	--首先计算图幅的经纬度范围
	meshInfo.MinLongitude = 0;
	meshInfo.MaxLongitude = 180;
	meshInfo.MinLatitude = -90;
	meshInfo.MaxLatitude = 90;	


	if ((g_arrMashs[1] & nMeshID) = g_arrMashs[1]) THEN
	
		meshInfo.MinLongitude := -180;
		meshInfo.MaxLongitude := 0;
		meshInfo.MinLatitude := -90;
		meshInfo.MaxLatitude := 90;
		
	END IF;

	nSubCode := g_arrMashs[2] & nMeshID;
	nSubCode := nSubCode >> 24;
	
	CASE nSubCode
	WHEN 0 THEN
		meshInfo.MaxLongitude := meshInfo.MinLongitude + 0.5*(meshInfo.MaxLongitude - meshInfo.MinLongitude);
		meshInfo.MinLatitude := meshInfo.MinLatitude + 0.5*(meshInfo.MaxLatitude - meshInfo.MinLatitude);
	WHEN 1 THEN
		meshInfo.MinLongitude := meshInfo.MinLongitude + 0.5*(meshInfo.MaxLongitude - meshInfo.MinLongitude);
		meshInfo.MinLatitude := meshInfo.MinLatitude + 0.5*(meshInfo.MaxLatitude - meshInfo.MinLatitude);	
	WHEN 2 THEN
		meshInfo.MaxLongitude := meshInfo.MinLongitude + 0.5*(meshInfo.MaxLongitude - meshInfo.MinLongitude);
		meshInfo.MaxLatitude := meshInfo.MinLatitude + 0.5*(meshInfo.MaxLatitude - meshInfo.MinLatitude);
	WHEN 3 THEN
		meshInfo.MinLongitude := meshInfo.MinLongitude + 0.5*(meshInfo.MaxLongitude - meshInfo.MinLongitude);
		meshInfo.MaxLatitude := meshInfo.MinLatitude + 0.5*(meshInfo.MaxLatitude - meshInfo.MinLatitude);	
	END CASE;	

	for i in 3 .. 14 LOOP
	
		nSubCode := g_arrMashs[i] & nMeshID;
		nSubCode := nSubCode>>28 - i * 2;
		
		CASE nSubCode
		WHEN 0 THEN
			meshInfo.MaxLongitude := meshInfo.MinLongitude + 0.5*(meshInfo.MaxLongitude - meshInfo.MinLongitude);
			meshInfo.MaxLatitude := meshInfo.MinLatitude + 0.5*(meshInfo.MaxLatitude - meshInfo.MinLatitude);
		WHEN 1 THEN
			meshInfo.MinLongitude := meshInfo.MinLongitude + 0.5*(meshInfo.MaxLongitude - meshInfo.MinLongitude);
			meshInfo.MaxLatitude := meshInfo.MinLatitude + 0.5*(meshInfo.MaxLatitude - meshInfo.MinLatitude);
		WHEN 2 THEN
			meshInfo.MaxLongitude := meshInfo.MinLongitude + 0.5*(meshInfo.MaxLongitude - meshInfo.MinLongitude);
			meshInfo.MinLatitude := meshInfo.MinLatitude + 0.5*(meshInfo.MaxLatitude - meshInfo.MinLatitude);	
		WHEN 3 THEN	
			meshInfo.MinLongitude := meshInfo.MinLongitude + 0.5*(meshInfo.MaxLongitude - meshInfo.MinLongitude);
			meshInfo.MinLatitude := meshInfo.MinLatitude + 0.5*(meshInfo.MaxLatitude - meshInfo.MinLatitude);	
		END CASE;

	END LOOP;


	-- 判断该图幅是否跨带
	nMinZoneID := GetZoneID(meshInfo.MinLongitude);
	nMaxZoneID := GetZoneID(meshInfo.MaxLongitude);
	meshInfo.IsCrossZone := (nMinZoneID != nMaxZoneID);

	-- 计算带号
	if (meshInfo.IsCrossZone) THEN -- 跨带了要计算，应该使用哪一个带
	
		-- 获取最小带号的边界范围
		dMinZoneMinX := 0.0;
		dMinZoneMaxX := 0.0;

		v := GetZoneBounds(nMinZoneID,dMinZoneMinX,dMinZoneMinX);
		
		dMinZoneMinX := v.v1;
		dMinZoneMaxX := v.v2;

		-- 将经度范围从[-180, 180]，映射到[0, 360]

		if (dMinZoneMaxX < 0) THEN
		
			dMinZoneMaxX := dMinZoneMaxX + 360.0;
		END IF;

		-- 将NDS图幅范围的经度也映射到[0, 360]
		dMeshMinX := meshInfo.MinLongitude;
		dMeshMaxX := meshInfo.MaxLongitude;

		if (dMeshMinX < 0) THEN
		
			dMeshMinX := dMeshMinX + 360.0;
			
		END IF;

		if (dMeshMaxX < 0) then
		
			dMeshMaxX := dMeshMaxX + 360.0;
			
		end if;

		-- 计算图幅的中央经线
		dMeshCentralX := dMeshMinX + 0.5*(dMeshMaxX - dMeshMinX);

		-- 查看两个带公共边界处距离NDS图幅中央经线关系
		if (dMeshCentralX < dMinZoneMaxX) then -- 说明图幅的数据大部分在带号稍微小的带中
		
			meshInfo.ZoneID := nMinZoneID;
		
		else
		
			meshInfo.ZoneID := nMaxZoneID;
			
		end if;
	
	else
	
		meshInfo.ZoneID := nMinZoneID;
	
	END IF;

	meshInfo := BuildMeshInfoBounds(meshInfo);
	
	--获取中央子午线
	meshInfo.centryMeridian = getZoneMeridian(meshInfo.ZoneID);
	
	return meshInfo;

end;
$$ language plpgsql;



--给定一个经度，计算该经度正常情况下，所在的带号
-- x 范围[-180.0， +180.0]
create or replace function GetZoneID(x float8) returns int4 as $$
declare

begin

 if x > 180.0 or x < -180.0 then
			return 0;
 end if;		

 --如果是西半球需要特殊处理一下
 if x < 1.5 then
			x := x + 360.0;
	end if;

	return floor(((x - 1.5) / 3.0) + 1)::int4;
  
end;
$$ language plpgsql;


--给定一个三度带带号，计算该带的最小经度和最大经度。
--nZoneID [1, 120]
--dMinLon [-180, 180]
--dMaxLon [-180, 180]
create or replace function GetZoneBounds( nZoneID int8, dMinLon float8, dMaxLon float8)returns return2float8 as $BODY$
declare
  val return2float8;
begin
	--初始化值
	val.v1 := 0.0;
	val.v2 := 0.0;
	
	if nZoneID < 1 or nZoneID > 120 then
			return val;
	end if;

	dMinLon := 1.5 + 3.0 * (nZoneID - 1);
	dMaxLon := dMinLon + 3.0;

	if dMinLon > 180.0 then 
			dMinLon := dMinLon - 360.0;
	end if;

	if dMaxLon > 180.0 then
			dMaxLon := dMaxLon - 360.0;
	end if;
	
	val.v1 := dMinLon;
	val.v2 :=  dMaxLon;
	
	return val;
	
end;
$BODY$  LANGUAGE 'plpgsql'			-- 指定函数的程序语言
    VOLATILE					-- 优化器不进行优化
    RETURNS NULL ON NULL INPUT; -- 当传入参数含有null时返回null
	


-- 将经纬度四至范围进行内插
create or replace function BuildMeshInfoBounds(mi MeshInfo) returns MeshInfo as $$
declare
	dIntervalLongitude float8;
	dIntervalLatitude float8;
	C_INTERPOLATION_POINT_COUNT int4 := 16;
	i int4 := 1;
begin

	mi.Bounds := NULL;
	dIntervalLongitude := (mi.MaxLongitude - mi.MinLongitude) / C_INTERPOLATION_POINT_COUNT;
	dIntervalLatitude := (mi.MaxLatitude - mi.MinLatitude) / C_INTERPOLATION_POINT_COUNT;

	--插入第一个点
	mi.Bounds := array_append(mi.Bounds, st_makepoint(mi.MinLongitude, mi.MinLatitude));

	-- 每一个边上中间增加16个点，以提高边框精度
	
	-- 左边
	for i in 1 .. C_INTERPOLATION_POINT_COUNT LOOP

		mi.Bounds := array_append(mi.Bounds, st_makepoint(mi.MinLongitude, mi.MinLatitude + i*dIntervalLatitude));
	
	END LOOP;

	mi.Bounds := array_append(mi.Bounds, st_makepoint(mi.MinLongitude,mi.MaxLatitude));			


	-- 上边
	for i in 1 .. C_INTERPOLATION_POINT_COUNT LOOP

		mi.Bounds := array_append(mi.Bounds, st_makepoint(mi.MinLongitude + i*dIntervalLongitude,mi.MaxLatitude));
	END LOOP;	
	
	mi.Bounds := array_append(mi.Bounds, st_makepoint(mi.MaxLongitude,mi.MaxLatitude));	


	-- 右边
	
	for i in 1 .. C_INTERPOLATION_POINT_COUNT LOOP

		mi.Bounds := array_append(mi.Bounds, st_makepoint(mi.MaxLongitude,mi.MaxLatitude - i*dIntervalLatitude));
		
	END LOOP;	
	
	mi.Bounds := array_append(mi.Bounds, st_makepoint(mi.MaxLongitude,mi.MinLatitude));		


	-- 下边
	
	for i in 1 .. C_INTERPOLATION_POINT_COUNT LOOP

		mi.Bounds := array_append(mi.Bounds, st_makepoint(mi.MaxLongitude - i *dIntervalLongitude,mi.MinLatitude));
		
	END LOOP;	
	
	mi.Bounds := array_append(mi.Bounds, st_makepoint(mi.MinLongitude,mi.MinLatitude));	
	
	RETURN mi;

end;
$$ language plpgsql;

create or replace function getZoneMeridian(nZoneID int8) returns float8 as $$
declare
dMinLon float8:= 0.0;
dMaxLon float8:= 0.0;
val return2float8;
begin

	val:=GetZoneBounds(nZoneID,dMinLon, dMaxLon);
	
	dMinLon := val.v1;
	dMaxLon := val.v2;
		
	return dMinLon + 0.5*(dMaxLon - dMinLon);
  
end;
$$ language plpgsql;

--///************************************************九宫格相关********************************select GetXY(20885647)
--通过格网ID获得行列号// colomn列// y行
create or replace function GetXY(meshId int8) returns return2float8 AS $$
DECLARE
    binaryStr TEXT;
    length INT;
    binaryXStr TEXT := '';
    binaryYStr TEXT := '';
    convertResult BOOLEAN;
	val return2float8;
BEGIN

    binaryStr := BinaryVector(meshId);

    length := length(binaryStr);
    IF length % 2 <> 0 THEN
        binaryStr := '0' || binaryStr;
    END IF;
	
	FOR i IN 1..length(binaryStr) BY 2 LOOP
        binaryYStr := binaryYStr || substr(binaryStr, i, 1);
        IF length(binaryStr) >= i + 1 THEN
            binaryXStr := binaryXStr || substr(binaryStr, i + 1, 1);
        END IF;
    END LOOP;

    val.v1 := Convert(binaryXStr);
    val.v2 := Convert(binaryYStr);
	
	return val;
	
END;
$$ LANGUAGE plpgsql; 

--整形转成二进制字符串select BinaryVector(20885647)
create or replace function BinaryVector(n int8) returns TEXT AS $$
DECLARE
    temp int8;
    L TEXT := '';
    s TEXT;
	binaryStr TEXT;
BEGIN
    temp := n;

    WHILE temp <> 0 LOOP
        s := CAST(temp % 2 AS TEXT);
        L := s || L;
        temp := temp >> 1;
    END LOOP;

    binaryStr := L;
	
	return binaryStr;
	
END;
$$ LANGUAGE plpgsql;


--二进制字符串转成整形 select Convert('0011111001011') 5699 , 1995
create or replace function Convert(buf TEXT) returns int8 AS $$
DECLARE
    i INT := 0;
    len INT := length(buf);
    c CHAR;
	convertOK BOOLEAN := true;
	res int8 := 0;
BEGIN

    FOR i IN 1..len LOOP
        c := substr(buf, i, 1);

        IF NOT (c = '0' OR c = '1') THEN
            convertOK := false;
            EXIT;
        END IF;

        res := res + (CAST(c AS INT) - 0) * pow(2, len - i);
		
    END LOOP;
	
	return res;
	
END;
$$ LANGUAGE plpgsql;

--获得网格周边网格// 包含本身 select GetEdgeMesh(20885647)
create or replace function GetEdgeMesh(meshid INT8) returns mesh_topo[] AS $$
DECLARE
    centre_mesh_row INT8;
    centre_mesh_colomn INT8;
    i INT;
    i_mesh_row INT8;
    i_mesh_colomn INT8;
    iMeshid INT8;
    id TEXT;
	edgelist mesh_topo[];
	edgeMeshes int8 [];
	val return2float8; 
	meshtopo mesh_topo;
BEGIN

    val := GetXY(meshid);
	
	centre_mesh_colomn := val.v1;
	centre_mesh_row := val.v2;
	
	edgeMeshes := GetTileNumList(meshid, 13);
 

    FOR i IN 1..ARRAY_LENGTH(edgeMeshes, 1) LOOP
        
		iMeshid := edgeMeshes[i];
        
		val := GetXY(iMeshid);
		
		i_mesh_colomn := val.v1;
		i_mesh_row := val.v2;

        IF i_mesh_row = centre_mesh_row THEN
            IF i_mesh_colomn = centre_mesh_colomn THEN
                id := 'center';
            ELSIF i_mesh_colomn > centre_mesh_colomn THEN
                id := 'right';
            ELSE
                id := 'left';
            END IF;
        ELSIF i_mesh_row < centre_mesh_row THEN
            IF i_mesh_colomn = centre_mesh_colomn THEN
                id := 'bottom';
            ELSIF i_mesh_colomn > centre_mesh_colomn THEN
                id := 'bottomright';
            ELSE
                id := 'bottomleft';
            END IF;
        ELSE
            IF i_mesh_colomn = centre_mesh_colomn THEN
                id := 'top';
            ELSIF i_mesh_colomn > centre_mesh_colomn THEN
                id := 'topright';
            ELSE
                id := 'topleft';
            END IF;
        END IF;
		
		meshtopo.key := id;
		meshtopo.mesh := iMeshid;		

        edgelist := ARRAY_APPEND(edgelist, meshtopo);
		
    END LOOP;
	
	return edgelist;
	
END;
$$ LANGUAGE plpgsql;

--获取网格周边网格,包含本身,按地图level-13级计算 select GetTileNumList(20885647,13)
CREATE OR REPLACE FUNCTION GetTileNumList(meshId INT8, level INT8)
RETURNS INT8[] AS $$
DECLARE
    maxY INT8 := 2 ^ level;
    maxX INT8 := 2 ^ (level + 1);
    listTileNum INT8[];
    irow INT8;
    icolomn INT8;
    i INT;
    j INT;
    tileNum INT8;
	val return2float8; 
BEGIN

    val := GetXY(meshId);
	icolomn := val.v1;
	irow := val.v2;

    FOR i IN -1..1 LOOP
        FOR j IN -1..1 LOOP
            IF icolomn + i >= 0 AND irow + j >= 0 AND icolomn + i < maxX AND irow + j < maxY THEN
                tileNum := GetTileNum(icolomn + i, irow + j);
                listTileNum := listTileNum || tileNum;
            END IF;
        END LOOP;
    END LOOP;

    RETURN listTileNum;
END;
$$ LANGUAGE plpgsql;  


--// 通过行列号获得格网ID select GetTileNum(5699 , 1995)  20885647 
CREATE OR REPLACE FUNCTION GetTileNum(icolomn INT8, irow INT8)
RETURNS INT8 AS $$
DECLARE
    binaryStrX TEXT := BinaryVector(icolomn);
    binaryStrY TEXT := BinaryVector(irow);
    binaryStr TEXT := '';
    i INT;
    c CHAR;
    convertResult BOOLEAN;
    result INT;
BEGIN

 FOR i IN 0..GREATEST(LENGTH(binaryStrX), LENGTH(binaryStrY)) - 1 LOOP
        IF i >= LENGTH(binaryStrX) THEN
            binaryStr := binaryStr || '0';
        ELSE
            c := SUBSTRING(binaryStrX FROM LENGTH(binaryStrX) - i FOR 1);
            binaryStr := binaryStr || c;
        END IF;

        IF i >= LENGTH(binaryStrY) THEN
            binaryStr := binaryStr || '0';
        ELSE
            c := SUBSTRING(binaryStrY FROM LENGTH(binaryStrY) - i FOR 1);
            binaryStr := binaryStr || c;
        END IF;
    END LOOP;

    result := Convert(Reverse(binaryStr));
    RETURN result;

END;
$$ LANGUAGE plpgsql;

-- WGS84三维经纬度转高斯经平面
-- geom 经纬度
-- nMeshID 图幅号
-- return 三维高斯经平面
     
create or replace function WGS842GKR(geom geometry,nMeshID int8) returns geometry as $$
declare
	meshInfo MeshInfo;
	proj4_w text;	
begin

	meshInfo := GetMeshInfo(nMeshID);
	proj4_w :='+proj=tmerc +datum=WGS84 +ellps=WGS84 +x_0=500000 +units=m +lon_0='|| meshInfo.centryMeridian;
	
	return ST_Transform(geom, proj4_w);
  
end;
$$ language plpgsql;

-- 高斯平面转WGS84三维经纬度
-- geom 高斯平面
-- nMeshID 图幅号
-- return WGS84三维经纬度
     
create or replace function GKR2WGS84(geom geometry,nMeshID int8) returns geometry as $$
declare
meshInfo MeshInfo;
proj4_w text;
begin

	meshInfo := GetMeshInfo(nMeshID);
	proj4_w :='+proj=tmerc +datum=WGS84 +ellps=WGS84 +x_0=500000 +units=m +lon_0='|| meshInfo.centryMeridian;
	
	return ST_Transform(geom, proj4_w,4326);
  
end;
$$ language plpgsql;

