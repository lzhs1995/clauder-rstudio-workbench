# Resource calibration boundary tests. These do not initialize a queue or call Mplus.
args<-commandArgs(trailingOnly=FALSE)
file_arg<-grep('^--file=',args,value=TRUE)
test_file<-normalizePath(sub('^--file=','',file_arg[1]),winslash='/',mustWork=TRUE)
repo_root<-normalizePath(file.path(dirname(test_file),'..'),winslash='/',mustWork=TRUE)
source(file.path(repo_root,'skills','mplusautomation-guide','scripts','accept_apim_v2.R'),local=TRUE)

calibration<-list(measured_engine=TRUE,engine_exited=TRUE,errors=list(),
  peak_private_gib=0.5,peak_rss_gib=0.4)

# boundary_case: the measured peak times the safety margin equals the declaration.
stopifnot(identical(apim_v2_calibrated_reservation(calibration,declared_gib=0.625),0.63))

# A declaration below the measured boundary must be rejected.
above_boundary<-tryCatch({
  apim_v2_calibrated_reservation(calibration,declared_gib=0.624999)
  FALSE
},error=function(e) TRUE)
stopifnot(above_boundary)

# Calibration without proof that an engine actually ran must be rejected.
unmeasured<-calibration
unmeasured$measured_engine<-NULL
missing_measurement<-tryCatch({apim_v2_calibrated_reservation(unmeasured);FALSE},error=function(e) TRUE)
stopifnot(missing_measurement)

# Peak selection uses the larger worker-plus-engine private or RSS measurement.
rss_dominates<-calibration
rss_dominates$peak_private_gib<-0.4
rss_dominates$peak_rss_gib<-0.5
stopifnot(identical(apim_v2_calibrated_reservation(rss_dominates),0.63))

cat('APIM calibration boundary tests PASS (4 cases)\n')
