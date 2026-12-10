# 校验 APIM 校准预留边界；不启动队列或调用 Mplus。
test_apim_v2_resource_calibration <- function(scripts_dir) {
  source(file.path(scripts_dir,'accept_apim_v2.R'),local=TRUE)

  calibration<-list(measured_engine=TRUE,engine_exited=TRUE,errors=list(),
    peak_private_gib=0.5,peak_rss_gib=0.4)

  # boundary_case：实测峰值乘安全系数恰好等于声明值时应通过。
  stopifnot(identical(apim_v2_calibrated_reservation(calibration,declared_gib=0.625),0.63))

  # 声明值低于实测边界时应拒绝。
  above_boundary<-tryCatch({
    apim_v2_calibrated_reservation(calibration,declared_gib=0.624999)
    FALSE
  },error=function(e) TRUE)
  stopifnot(above_boundary)

  # 缺少引擎实际运行标记时应拒绝。
  unmeasured<-calibration
  unmeasured$measured_engine<-NULL
  missing_measurement<-tryCatch({apim_v2_calibrated_reservation(unmeasured);FALSE},error=function(e) TRUE)
  stopifnot(missing_measurement)

  # boundary_case：浮点乘法略高于 0.21 时，向上取整不得低于所需预留。
  float_boundary<-calibration
  float_boundary$peak_private_gib<-0.168
  float_boundary$peak_rss_gib<-0.1
  float_reservation<-apim_v2_calibrated_reservation(float_boundary)
  stopifnot(float_reservation>=0.168*1.25,float_reservation>0.21)

  # RSS 高于 private peak 时必须按 RSS 计算。
  rss_dominates<-calibration
  rss_dominates$peak_private_gib<-0.4
  rss_dominates$peak_rss_gib<-0.5
  stopifnot(identical(apim_v2_calibrated_reservation(rss_dominates),0.63))

  cat('APIM 校准边界测试通过（5 例）\n')
  invisible(TRUE)
}

if(identical(environment(),globalenv())) {
  args<-commandArgs(trailingOnly=FALSE)
  file_arg<-grep('^--file=',args,value=TRUE)
  test_file<-normalizePath(sub('^--file=','',file_arg[1]),winslash='/',mustWork=TRUE)
  test_apim_v2_resource_calibration(dirname(test_file))
}
