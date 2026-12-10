# 校验 APIM 校准预留边界；不启动队列或调用 Mplus。
test_apim_v2_resource_calibration <- function(scripts_dir) {
  source(file.path(scripts_dir,'accept_apim_v2.R'),local=TRUE)
  fails<-function(expression)inherits(tryCatch({force(expression);NULL},error=identity),'error')

  calibration<-list(measured_engine=TRUE,engine_exited=TRUE,errors=list(),
    peak_private_gib=0.5,peak_rss_gib=0.4)

  # 校准值向上取整后必须覆盖实测峰值与安全系数的乘积。
  calibrated<-apim_v2_calibrated_reservation(calibration)
  stopifnot(calibrated>=0.5*1.25,identical(calibrated,0.63))

  # 缺少引擎实际运行标记时应拒绝。
  unmeasured<-calibration
  unmeasured$measured_engine<-NULL
  stopifnot(fails(apim_v2_calibrated_reservation(unmeasured)))

  # 校准峰值为零、逻辑值或整数时均拒绝。
  zero_peak<-calibration
  zero_peak$peak_private_gib<-0.0
  logical_peak_true<-calibration
  logical_peak_true$peak_private_gib<-TRUE
  logical_peak_false<-calibration
  logical_peak_false$peak_private_gib<-FALSE
  integer_peak<-calibration
  integer_peak$peak_private_gib<-1L
  stopifnot(fails(apim_v2_calibrated_reservation(zero_peak)),
    fails(apim_v2_calibrated_reservation(logical_peak_true)),
    fails(apim_v2_calibrated_reservation(logical_peak_false)),
    fails(apim_v2_calibrated_reservation(integer_peak)))

  # boundary_case：浮点乘法略高于 0.21 时，向上取整不得低于所需预留。
  float_boundary<-calibration
  float_boundary$peak_private_gib<-0.168
  float_boundary$peak_rss_gib<-0.1
  float_reservation<-apim_v2_calibrated_reservation(float_boundary)
  stopifnot(float_reservation>=0.168*1.25,float_reservation>0.21)

  # 配置下限高于派生值时保留配置值。
  lower_calibration<-float_boundary
  lower_used<-apim_v2_benchmark_reservation(0.55,lower_calibration)
  stopifnot(lower_used$calibrated_gib<0.55,identical(lower_used$used_gib,0.55))

  # 派生值高于配置下限时采用派生值。
  higher_calibration<-calibration
  higher_calibration$peak_private_gib<-0.464241
  higher_calibration$peak_rss_gib<-0.178352
  higher_used<-apim_v2_benchmark_reservation(0.55,higher_calibration)
  stopifnot(higher_used$calibrated_gib>0.55,
    identical(higher_used$used_gib,higher_used$calibrated_gib),
    identical(higher_used$calibrated_gib,0.59))

  # boundary_case：派生值与配置下限相同时两者相同。
  equal_used<-apim_v2_benchmark_reservation(0.63,calibration)
  stopifnot(identical(equal_used$calibrated_gib,equal_used$used_gib))

  # RSS 高于 private peak 时必须按 RSS 计算。
  rss_dominates<-calibration
  rss_dominates$peak_private_gib<-0.4
  rss_dominates$peak_rss_gib<-0.5
  stopifnot(identical(apim_v2_calibrated_reservation(rss_dominates),0.63))

  cat('APIM 校准边界测试通过（8 例）\n')
  invisible(TRUE)
}

if(identical(environment(),globalenv())) {
  args<-commandArgs(trailingOnly=FALSE)
  file_arg<-grep('^--file=',args,value=TRUE)
  test_file<-normalizePath(sub('^--file=','',file_arg[1]),winslash='/',mustWork=TRUE)
  test_apim_v2_resource_calibration(dirname(test_file))
}
