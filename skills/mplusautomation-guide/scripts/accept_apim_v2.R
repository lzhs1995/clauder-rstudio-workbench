# 原生RStudio异步调用入口；每阶段有持久状态，重入复用既有输出。
apim_v2_calibrated_reservation <- function(calibration) {
  if(!is.list(calibration)||!isTRUE(calibration$measured_engine))
    stop('Native engine calibration is missing measured_engine=TRUE',call.=FALSE)
  if(!isTRUE(calibration$engine_exited)||length(calibration$errors))
    stop('Native engine calibration did not complete cleanly',call.=FALSE)
  peak_values<-calibration[c('peak_private_gib','peak_rss_gib')]
  valid_peak<-function(peak)is.double(peak)&&length(peak)==1L&&is.finite(peak)&&peak>0
  if(length(peak_values)!=2L||!all(vapply(peak_values,valid_peak,logical(1))))
    stop('Native engine calibration peaks must be positive doubles',call.=FALSE)
  peaks<-unlist(peak_values,use.names=FALSE)
  safety_margin<-1.25
  reservation_step_gib<-0.01
  required<-max(peaks)*safety_margin
  reservation<-ceiling(required/reservation_step_gib)*reservation_step_gib
  if(reservation<required)reservation<-reservation+reservation_step_gib
  reservation
}

apim_v2_benchmark_reservation <- function(configured_gib,calibration) {
  if(!is.double(configured_gib)||length(configured_gib)!=1L||!is.finite(configured_gib)||configured_gib<=0)
    stop('Configured memory reservation must be a positive double',call.=FALSE)
  calibrated_gib<-apim_v2_calibrated_reservation(calibration)
  list(calibrated_gib=calibrated_gib,used_gib=max(configured_gib,calibrated_gib))
}

accept_apim_v2 <- function(skill_root,root,engine,python,stage=c('prepare','matrix','templates','benchmark','report')) {
  source(file.path(skill_root,'scripts','workflow.R'),local=TRUE)
  source(file.path(skill_root,'assets','example_config_v2.R'),local=TRUE)
  dir.create(root,recursive=TRUE,showWarnings=FALSE)
  # Inputs live beside the run root.  Keeping them outside the root is part of
  # the isolation contract and also makes the acceptance script safe to rerun.
  fixture<-file.path(dirname(root),paste0(basename(root),'_inputs'));dir.create(fixture,recursive=TRUE,showWarnings=FALSE)
  for(b in c(FALSE,TRUE)) {
    path<-file.path(fixture,if(b)'B.csv' else 'A.csv')
    if(!file.exists(path))write_apim_v2_example_data(path,seed=if(b)9519L else 4105L,renamed=b)
  }
  status<-function(phase,message) {
    apim_progress(phase,message)
    apim_json(list(stage=phase,message=message,worker=Sys.getpid(),updated_at=format(Sys.time(),tz='UTC',usetz=TRUE)),file.path(root,'acceptance_state.json'))
  }
  configs<-list()
  for(b in c(FALSE,TRUE))for(method in c('spouse_cluster_MLR_delta','row_ML_BCbootstrap')) {
    id<-paste(if(b)'B' else 'A',if(method=='spouse_cluster_MLR_delta')'MLR' else 'BC',sep='_')
    configs[[id]]<-example_apim_config_v2(file.path(fixture,if(b)'B.csv' else 'A.csv'),file.path(root,'runs',id),engine,python,b,method)
  }
  for(id in names(configs)) {
    cfg<-configs[[id]]
    if('prepare'%in%stage){status('acceptance_compile',id);run_apim_workflow(cfg,stages=c('check','prepare','compile'))}
    if('matrix'%in%stage){status('acceptance_matrix',id);run_apim_workflow(cfg)}
  }
  if('templates'%in%stage) {
    if(!file.exists(file.path(configs$A_MLR$output_dir,'templates','apim.txt')))
      run_apim_workflow(configs$A_MLR,stages=c('check','prepare','compile'))
    cfg<-configs$A_MLR;cfg$output_dir<-file.path(root,'runs','complete_template');cfg$designs<-cfg$designs['apim']
    template<-file.path(configs$A_MLR$output_dir,'templates','apim.txt')
    cfg$template_bundles<-list(apim=list(template=template,sha256=apim_sha(template,TRUE),
      expected_files=paste0(names(plan_apim_workflow(cfg)$models),'.inp')))
    status('acceptance_complete_template','Two complete template fits');run_apim_workflow(cfg)
    configs$complete_template<-cfg
  }
  if('benchmark'%in%stage) {
    # 使用指定校准模型的回执，不以其他模型观测到的峰值代替。
    calibration<-file.path(configs$A_BC$output_dir,'models','apim_sample1_x1_y1_m1_w1_step1','attempts','001','resource_measurement.json')
    calibration_sha256<-apim_sha(calibration,TRUE)
    calibration_receipt<-jsonlite::read_json(calibration,simplifyVector=FALSE)
    for(cap in 1:2) {
      cfg<-configs$A_BC;cfg$output_dir<-file.path(root,'runs',paste0('benchmark_',cap));cfg$designs<-cfg$designs['apim']
      cfg$designs$apim$steps<-setNames(rep(list(list(equal=list())),4),paste0('replicate',1:4))
      cfg$execution$max_parallel<-cap;cfg$execution$calibration<-calibration
      declared_incremental_peak_gib<-cfg$resource$incremental_peak_gib
      reservations<-apim_v2_benchmark_reservation(declared_incremental_peak_gib,calibration_receipt)
      cfg$resource$incremental_peak_gib<-reservations$used_gib
      status('acceptance_benchmark',paste('slots',cap,'four fixed-specification calls'))
      started<-Sys.time();run_apim_workflow(cfg)
      apim_json(list(slots=cap,elapsed_seconds=as.numeric(difftime(Sys.time(),started,units='secs')),
        actual_overlap='verify worker and engine intervals before asserting parallel speedup',
        declared_incremental_peak_gib=declared_incremental_peak_gib,
        calibrated_reservation_gib=reservations$calibrated_gib,
        used_incremental_peak_gib=reservations$used_gib,
        calibration_receipt_path=calibration,
        calibration_receipt_sha256=calibration_sha256),file.path(cfg$output_dir,'benchmark.json'))
      configs[[paste0('benchmark_',cap)]]<-cfg
    }
  }
  saveRDS(configs,file.path(root,'acceptance_configs.rds'))
  status('acceptance_stage_finished',paste(stage,collapse=', '))
  invisible(configs)
}
