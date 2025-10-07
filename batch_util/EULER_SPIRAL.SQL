
DROP TYPE IF EXISTS SpiralPoint CASCADE;
CREATE TYPE SpiralPoint AS(
	x double precision,
	y double precision,
	t double precision
);


DROP TYPE IF EXISTS SpiralParameter CASCADE;
CREATE TYPE SpiralParameter AS(
	length double precision,
	initCurv double precision,
	dCurv double precision 
);


--枚举类
DROP TYPE IF EXISTS ShapeType CASCADE;
CREATE TYPE ShapeType AS ENUM ( 
	'LINE', 	
	'ARC',			
	'BIARC',		 
	'INVALID' 		
);

DROP TYPE IF EXISTS ReturnParameter CASCADE;
CREATE TYPE ReturnParameter AS(
	p1 SpiralParameter,
	p2 SpiralParameter,
	sType ShapeType 
);


--生成欧拉螺旋线
CREATE 
	OR REPLACE FUNCTION CreateEulerSpiral ( in_geom geometry, out_geom geometry,mesh text,pt_num INT) RETURNS geometry AS $$ DECLARE

	start SpiralPoint;
	goal SpiralPoint;
	start1 SpiralPoint;
	goal1 SpiralPoint;
	start2 SpiralPoint;
	goal2 SpiralPoint;
	
	pos SpiralPoint; 
	
	spar SpiralParameter;
	spar1 SpiralParameter;
	spar2 SpiralParameter;
	
	len double precision := 0.0;
	mid_z double precision := 0.0;
	
	in_geom_gkr geometry;
	out_geom_gkr geometry;
	
	s_in_pt geometry;
	e_in_pt geometry;
	
	s_out_pt geometry;
	e_out_pt geometry;
	
	array_geom geometry[];
	
	res_geom geometry;	
	
	in_point geometry;
	out_point geometry;
	mid_point geometry;
	in_ang double precision := 0.0;
	out_ang double precision := 0.0;
	tmp_geom geometry;
		
	ifReverse boolean := false;
	
BEGIN 
	
	--如果线段不合法返回空
	IF st_npoints(in_geom) < 2 OR st_npoints(out_geom) < 2 THEN
		RETURN NULL;
	END IF;

	--给几何赋坐标系4326,如果不是84坐标系转平面为空
	in_geom := st_setsrid(in_geom, 4326);
	out_geom := st_setsrid(out_geom, 4326);
	--先将84坐标转平面
	in_geom_gkr := WGS842GKR(in_geom,mesh::int8);
	out_geom_gkr := WGS842GKR(out_geom,mesh::int8);
	
	--获取进入线段的最后两个点
	s_in_pt := st_pointn(in_geom_gkr, st_npoints(in_geom_gkr) - 1);
	e_in_pt := st_pointn(in_geom_gkr, st_npoints(in_geom_gkr));
	--获取退出线段的开始两个点
	s_out_pt := st_pointn(out_geom_gkr, 1);
	e_out_pt := st_pointn(out_geom_gkr, 2);
	
	--起种点的平均z值
	mid_z := (st_z(e_in_pt) +st_z(s_out_pt))/2;	
	
	--给起终点赋值
	start1.x := st_x(e_in_pt);
	start1.y := st_y(e_in_pt);
	start1.t := getAngleOfVector(st_x(e_in_pt) - st_x(s_in_pt), st_y(e_in_pt)-st_y(s_in_pt));
	goal1.x := st_x(s_out_pt);
	goal1.y := st_y(s_out_pt);
	goal1.t := getAngleOfVector(st_x(e_out_pt) - st_x(s_out_pt), st_y(e_out_pt)-st_y(s_out_pt));
	
	--通过起终点获取参数
	spar1 := getParameter(start1,goal1,100000);
	
	
	 --反向计算
	s_in_pt := st_pointn(ST_Reverse(out_geom_gkr), st_npoints(out_geom_gkr) - 1);
	e_in_pt := st_pointn(ST_Reverse(out_geom_gkr), st_npoints(out_geom_gkr));
	--获取退出线段的开始两个点
	s_out_pt := st_pointn(ST_Reverse(in_geom_gkr), 1);
	e_out_pt := st_pointn(ST_Reverse(in_geom_gkr), 2);
	
	--给起终点赋值
	start2.x := st_x(e_in_pt);
	start2.y := st_y(e_in_pt);
	start2.t := getAngleOfVector(st_x(e_in_pt) - st_x(s_in_pt), st_y(e_in_pt)-st_y(s_in_pt));
	goal2.x := st_x(s_out_pt);
	goal2.y := st_y(s_out_pt);
	goal2.t := getAngleOfVector(st_x(e_out_pt) - st_x(s_out_pt), st_y(e_out_pt)-st_y(s_out_pt));
	
	--通过起终点获取参数
	spar2 := getParameter(start2,goal2,100000);
	
	
	IF spar1.length < spar2.length THEN
		spar := spar1;
        start := start1;
        goal := goal1;
	ELSE
		spar := spar2;
        start := start2;
        goal := goal2;
        ifReverse = true;
	END IF;
	
	RAISE NOTICE 'spar：%', spar;
	
	--计算欧拉螺旋曲线的所有点
	 WHILE len <= spar.length LOOP
        pos := getEndPoint(len, spar.dCurv, spar.initCurv, start.x, start.y, start.t);	
		array_geom := array_append(array_geom, st_makepoint(pos.x, pos.y,mid_z)); 
        len := len + spar.length / pt_num;
    END LOOP;
	
	--构建曲线
	res_geom := st_makeline(array_geom);
	
	--更新曲线的起终点为输入点
	--res_geom := st_setpoint(res_geom, 0, e_in_pt);
	--res_geom := st_setpoint(res_geom, -1, s_out_pt);
	
	--坐标转换
	res_geom := GKR2WGS84(res_geom,mesh::int8);
	
	--对几何进行截取	
	res_geom := st_round_geom(res_geom,8,3);
	
	IF ifReverse THEN
		
		RETURN ST_Reverse(res_geom);
		
	ELSE	
	
		RETURN res_geom;
		
	END IF;
	
	

END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION generate_droplet_curve(entry_link geometry, exit_link geometry)
RETURNS geometry AS $$
DECLARE
    entry_end geometry;
    exit_start geometry;
    mid_point geometry;
    control_point geometry;
    droplet_curve geometry;
    t double precision;
    t_step double precision := 0.1;
    points geometry := 'MULTIPOINT EMPTY';
BEGIN
    -- 获取进入线的终点和退出线的起点
    entry_end := ST_EndPoint(entry_link);
    exit_start := ST_StartPoint(exit_link);

    -- 计算中点和控制点
    mid_point := ST_MakePoint((ST_X(entry_end) + ST_X(exit_start)) / 2, (ST_Y(entry_end) + ST_Y(exit_start)) / 2);
    control_point := ST_MakePoint(ST_X(mid_point), ST_Y(mid_point) + ABS(ST_X(entry_end) - ST_X(exit_start)) / 2);

    -- 生成水滴曲线的点
    FOR t IN 0.0..1.0 BY t_step LOOP
        points := ST_AddPoint(points, ST_MakePoint(
            (1 - t) * ST_X(entry_end) + t * ST_X(exit_start),
            (1 - t) * ST_Y(entry_end) + t * ST_Y(exit_start) + SIN(t * PI()) * ST_Y(control_point)
        ));
    END LOOP;

    -- 创建水滴曲线
    droplet_curve := ST_MakeLine(points);

    -- 将水滴曲线连接到进入线和退出线上
    RETURN droplet_curve;
END;
$$ LANGUAGE plpgsql;


CREATE OR REPLACE FUNCTION getEndPointFromCurvature(length double precision, curvStart double precision, curvEnd double precision, initX double precision DEFAULT 0.0, initY double precision DEFAULT 0.0, initTheta double precision DEFAULT 0.0) RETURNS SpiralPoint AS $$
DECLARE   

BEGIN

  RETURN getEndPoint(length, (curvEnd - curvStart) / length, curvStart, initX, initY, initTheta);
  
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION getEndPoint(length double precision, dCurv double precision, initCurv double precision DEFAULT 1000.0, initX double precision DEFAULT 0.0, initY double precision DEFAULT 0.0, initTheta double precision DEFAULT 0.0)
RETURNS SpiralPoint AS $$
DECLARE
  pos SpiralPoint;
  a double precision;
  x double precision;
  y double precision; 
  theta double precision;
BEGIN
  IF dCurv = 0.0 AND initCurv = 0.0 THEN
    -- Straight line.
    pos.x := length * cos(initTheta);
    pos.y := length * sin(initTheta);
  ELSIF dCurv = 0.0 AND initCurv != 0.0 THEN
    -- Arc
    x := sin(initCurv * length) / initCurv;
    y := (1.0 - cos(initCurv * length) ) / initCurv;

    pos.x := x * cos(initTheta) - y * sin(initTheta);
    pos.y := x * sin(initTheta) + y * cos(initTheta);
  ELSE
   
      a := 1.0 / sqrt(pi() * abs(dCurv));
      x := fresnel_cos_integral((initCurv + dCurv * length) * a) - fresnel_cos_integral(initCurv * a);
      y := fresnel_sin_integral((initCurv + dCurv * length) * a) - fresnel_sin_integral(initCurv * a);
      theta := initTheta - initCurv * initCurv * 0.5 / dCurv;
   
      IF dCurv < 0.0 THEN
        x := -1.0 * x;
      END IF;

      pos.x := pi() * a * (x * cos(theta) - y * sin(theta));
      pos.y := pi() * a * (x * sin(theta) + y * cos(theta));
   
  END IF;

  pos.x := pos.x + initX;
  pos.y := pos.y + initY;
  pos.t := dCurv * length * length / 2.0 + initCurv * length + initTheta;

  RETURN pos;
  
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION getAngleOfVector(x double precision, y double precision)
RETURNS double precision AS $$
DECLARE
  angle double precision;
BEGIN
  angle := atan2(y,x);
  IF angle < 0 THEN
    angle := angle + 2.0 * pi();
  END IF;
  RETURN angle;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION calcArcLen(t0 double precision, t1 double precision, curv double precision)
RETURNS double precision AS $$
DECLARE
  num double precision;
BEGIN
  num := t1 - t0;
  IF curv < 0 AND num > 0 THEN
    num := num - 2.0 * pi();
  ELSIF curv > 0 AND num < 0 THEN
    num := num + 2.0 * pi();
  END IF;
  RETURN num / curv;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION calcJoinTheta(start SpiralPoint, goal SpiralPoint, kStart double precision, kGoal double precision)
RETURNS double precision AS $$
BEGIN
  RETURN getAngleOfVector(
    (-kStart * kGoal * (goal.y - start.y) + kGoal * cos(start.t) - kStart * cos(goal.t)) / (kGoal - kStart), 
    ( kStart * kGoal * (goal.x - start.x) + kGoal * sin(start.t) - kStart * sin(goal.t)) / (kGoal - kStart));
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION calcBiarcSolution(start SpiralPoint, goal SpiralPoint, p1 SpiralParameter, p2 SpiralParameter)
RETURNS ReturnParameter AS $$
DECLARE
  type ShapeType := 'INVALID'; 
  dx double precision := goal.x - start.x;
  dy double precision := goal.y - start.y;
  L double precision := sqrt(dx*dx + dy*dy);
  angle double precision :=  getAngleOfVector(dx, dy);
  angle_mean double precision := (start.t + goal.t) * 0.5;
  k1 double precision;
  k2 double precision;
  k3 double precision;
  k4 double precision;
  theta_join double precision;
  L1 double precision;
  L2 double precision;
  L3 double precision;
  L4 double precision;
  
  res ReturnParameter;
  
BEGIN

  WHILE angle_mean > 2.0 * pi() LOOP
    angle_mean := angle_mean - 2.0 * pi();
  END LOOP;
  
  WHILE angle_mean < - 2.0 * pi() LOOP
    angle_mean := angle_mean + 2.0 * pi();
  END LOOP;

  IF angle = angle_mean THEN
		k1 := 0.0;
		k2 := 0.0;
		L1 := 0.0;
		L2 := 0.0;
    IF angle = start.t THEN
      -- Straight line.
      type := 'LINE';
      k1 := 0.0;
      k2 := 0.0;
      L1 := 0.5 * L;
	  L2 := 0.5 * L;
    ELSE
      -- Same Arc.
      type := 'ARC';
      k1 := -2.0 * sin(0.5 * (start.t - goal.t)) / L;
	  k2 := -2.0 * sin(0.5 * (start.t - goal.t)) / L;
      IF angle_mean = 0.0 THEN
        L1 := 0.25 * pi() * L;
		L2 := 0.25 * pi() * L;
      ELSE
        L1 := L * (goal.t + start.t)/ 4.0 / sin(angle_mean);
		L2 := L * (goal.t + start.t)/ 4.0 / sin(angle_mean);
      END IF;
    END IF;

    p1.initCurv := k1;
    p1.dCurv := 0.0;
    p1.length := L1;
    p2.initCurv := k2;
    p2.dCurv := 0.0;
    p2.length := L2;
  ELSE
    -- biarc.
    type := 'BIARC';
    k1 := -4.0 * sin((3.0 * start.t + goal.t) / 4.0 - angle) * cos((goal.t - start.t) / 4.0) / L;
    k2 :=  4.0 * sin((start.t + 3.0 * goal.t) / 4.0 - angle) * cos((goal.t - start.t) / 4.0) / L;
    k3 :=  4.0 * cos((3.0 * start.t + goal.t) / 4.0 - angle) * sin((goal.t - start.t) / 4.0) / L;
    k4 :=  4.0 * cos((start.t + 3.0 * goal.t) / 4.0 - angle) * sin((goal.t - start.t) / 4.0) / L;

    theta_join := calcJoinTheta(start, goal, k1, k2);
    L1 := CASE WHEN k1 = 0 THEN L * sin(0.5 * (goal.t + start.t) - angle) / sin(0.5 * (start.t - goal.t)) ELSE calcArcLen(start.t, theta_join, k1) END;
	
    L2 := CASE WHEN k2 = 0 THEN L * sin(0.5 * (goal.t + start.t) - angle) / sin(0.5 * (start.t - goal.t)) ELSE calcArcLen(theta_join, goal.t, k2) END;


    theta_join := calcJoinTheta(start, goal, k3, k4);
    L3 := CASE WHEN k3 = 0 THEN L * sin(0.5 * (goal.t + start.t) - angle) / sin(0.5 * (goal.t - start.t)) ELSE calcArcLen(start.t, theta_join, k3) END;
	
    L4 := CASE WHEN k4 = 0 THEN L * sin(0.5 * (goal.t + start.t) - angle) / sin(0.5 * (start.t - goal.t)) ELSE calcArcLen(theta_join, goal.t, k4) END;
	

    IF L1+L2 < L3+L4 OR goal.t = start.t THEN
      p1.length := L1;
      p2.length := L2;
      p1.initCurv := k1;
      p2.initCurv := k2;
    ELSE
      p1.length := L3;
      p2.length := L4;
      p1.initCurv := k3;
      p2.initCurv := k4;
    END IF;
  END IF;

  --赋值返回值
	res.p1 := p1;
	res.p2 := p2;
	res.stype := type;
  
  return res;
  
END;
$$ LANGUAGE plpgsql;


CREATE 
	OR REPLACE FUNCTION calcInitialEstimate ( start IN SpiralPoint, goal IN SpiralPoint,p1 SpiralParameter,p2  SpiralParameter) RETURNS ReturnParameter AS $$ DECLARE
	
	res ReturnParameter;

BEGIN 
  
	res := calcBiarcSolution(start, goal, p1, p2);
	
	p1 := res.p1;
	p2 := res.p2;

	
	p1.length := p1.length + p2.length;
	
	res.p1 := p1;
	
	return res;
END;
$$ LANGUAGE plpgsql;

CREATE 
	OR REPLACE FUNCTION computeError ( start IN SpiralPoint, goal IN SpiralPoint,param SpiralParameter) RETURNS double precision AS $$ DECLARE

	dCurv double precision;
	est SpiralPoint;
	dx double precision; 
	dy double precision; 
	dt double precision; 
	error double precision;
BEGIN 
  dCurv := 2.0 * (goal.t - start.t - param.initCurv * param.length) / param.length / param.length;
  est := getEndPoint(param.length, dCurv, param.initCurv, start.x, start.y, start.t);
  dx := est.x - goal.x;
  dy := est.y - goal.y;
  dt := 0.0;
  --// est.t - goal.t;
  error := sqrt(dx * dx + dy * dy + abs(dt));
  return error;
END;
$$ LANGUAGE plpgsql;

--以迭代方式求解
CREATE OR REPLACE FUNCTION solveIteratively(start_point SpiralPoint, goal_point SpiralPoint, init_param SpiralParameter, num_itr double precision) RETURNS SpiralParameter AS $$
DECLARE
  error double precision :=computeError(start_point, goal_point, init_param);
  prev_error double precision := 1.0e9;
  error_step double precision := 0.1;
  epsilon double precision := 1.0e-5;
  eps_error double precision := 0.1;
  est_k double precision := init_param.initCurv;
  est_l double precision := init_param.length;
  errors double precision[] := ARRAY[0.0, 0.0, 0.0, 0.0];
  step_param SpiralParameter;
  min_errors_index integer;
  res SpiralParameter;
BEGIN

  FOR i IN 1..num_itr LOOP
    
    IF error < epsilon THEN
      EXIT;
    END IF;

    step_param.length := est_l;

    step_param.initCurv := est_k + error_step; errors[1] := computeError(start_point, goal_point, step_param);
    step_param.initCurv := est_k - error_step; errors[2] := computeError(start_point, goal_point, step_param);
    
    step_param.initCurv := est_k;
    step_param.length := est_l + error_step; errors[3] := computeError(start_point, goal_point, step_param);

    errors[4] := (SELECT max(x) + 1.0 FROM unnest(errors) x);

    IF est_l > error_step THEN
      step_param.initCurv := est_k;
      step_param.length := est_l - error_step;
      errors[4] := computeError(start_point, goal_point, step_param);
    END IF;

    SELECT INTO min_errors_index array_position(errors, (SELECT min(x) FROM unnest(errors) x));

    error := errors[min_errors_index];

    IF error > prev_error THEN
		error_step := error_step * 0.5;
    ELSIF min_errors_index = 1 THEN
        est_k := est_k + error_step;
    ELSIF min_errors_index = 2 THEN
        est_k := est_k - error_step;
    ELSIF min_errors_index = 3 THEN
        est_l := est_l + error_step;
    ELSIF est_l > error_step THEN
        est_l := est_l - error_step;
    END IF; 

    prev_error := error;
	
  END LOOP;
  
  res.length = est_l;
  res.initCurv = est_k;

  RETURN res;
  
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION getParameter(start SpiralPoint, goal SpiralPoint,  maxItrNum INTEGER)
RETURNS SpiralParameter AS $$
DECLARE
  est SpiralParameter;
  p2 SpiralParameter;
  stype ShapeType;
  res ReturnParameter;
BEGIN

  res := calcInitialEstimate(start, goal, est, p2);
  
  stype := res.sType;
  est := res.p1;
  p2 := res.p2;
  
  est.dcurv := 0.0;
  IF maxItrNum IS NULL THEN
    maxItrNum := 100;
  END IF;
  
  IF stype = 'BIARC' THEN
    est := solveIteratively(start, goal, est, maxItrNum);

    est.dcurv := 2.0 * (goal.t - start.t - (est.initCurv * est.length)) / est.length / est.length;
  END IF;

  RETURN est;
  
END;
$$ LANGUAGE plpgsql;