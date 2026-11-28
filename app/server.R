server <- function(input, output, session) {
  candidates <- unique(c(getwd(),
    normalizePath(file.path(getwd(),".."),mustWork=FALSE),
    normalizePath(file.path(getwd(),"../.."),mustWork=FALSE)))
  valid_root <- candidates[vapply(candidates,function(p)
    file.exists(file.path(p,"R","validate_inputs.R")),logical(1))]
  if(!length(valid_root)) stop("Could not locate the ConcreteWise repository root.")
  project_root <- valid_root[[1]]
  source(file.path(project_root,"R","validate_inputs.R"),local=TRUE)
  source(file.path(project_root,"R","safety_assessment.R"),local=TRUE)
  source(file.path(project_root,"R","load_model.R"),local=TRUE)
  source(file.path(project_root,"R","predict_strength.R"),local=TRUE)
  source(file.path(project_root,"R","generate_report.R"),local=TRUE)
  model <- load_concrete_model(file.path(project_root,"models","bart_concrete_model.rds"))
  result <- shiny::reactiveVal(NULL)
  history_file <- file.path(project_root,"data","prediction_history.csv")

  shiny::observeEvent(input$go_calculator,
    shiny::updateNavbarPage(session,"main_nav","calculator"))

  output$model_status <- shiny::renderUI({
    if(is.null(model)) shiny::div(class="notice notice-warning",
      shiny::strong("Prediction engine not configured."),
      shiny::p("No trained BART model was found. Run scripts/train_bart_model.R first. No placeholder prediction will be shown."))
    else shiny::div(class="notice notice-success",
      shiny::strong("BART model loaded."),
      shiny::p(paste(model$metadata$ntree,"trees ·",model$metadata$nskip,
        "burn-in sweeps ·",model$metadata$ndpost,"posterior draws")))
  })

  target_value <- shiny::reactive({
    if(identical(input$target_preset,"custom")) input$target_custom
    else suppressWarnings(as.numeric(input$target_preset))
  })
  mix_values <- shiny::reactive({
    vals <- lapply(concrete_predictors,function(nm) input[[nm]])
    names(vals) <- concrete_predictors
    vals
  })

  shiny::observeEvent(input$predict_btn, {
    result(NULL)
    tryCatch({
      target <- target_value()
      if(length(target)!=1L || !is.finite(target) || target<=0)
        stop("Enter a valid positive target strength in MPa.")
      checked <- validate_mix_inputs(mix_values(),
        if(!is.null(model)) model$domain else NULL)
      if(is.null(model))
        stop("Prediction engine is not configured. Run scripts/train_bart_model.R first.")
      pred <- predict_concrete_strength(model,checked$values)
      if(!(pred$lower <= pred$prediction && pred$prediction <= pred$upper))
        stop("Predictive interval integrity check failed.")
      assess <- assess_target(pred$lower,pred$upper,target)
      obj <- list(inputs=checked$values,target=target,prediction=pred,
        assessment=assess,warnings=checked$warnings,created=as.character(Sys.time()))
      result(obj)
      row <- data.frame(Timestamp=obj$created,as.list(checked$values),
        Target=target,Predicted=pred$prediction,Lower95=pred$lower,
        Upper95=pred$upper,Assessment=assess$label,check.names=FALSE)
      dir.create(file.path(project_root,"data"),showWarnings=FALSE)
      if(file.exists(history_file))
        utils::write.table(row,history_file,sep=",",row.names=FALSE,
          col.names=FALSE,append=TRUE)
      else utils::write.csv(row,history_file,row.names=FALSE)
    },error=function(e) shiny::showNotification(conditionMessage(e),
      type="error",duration=10))
  })

  output$prediction_summary <- shiny::renderUI({
    z <- result()
    if(is.null(z)) return(shiny::div(class="empty-state",
      shiny::h4("Your prediction will appear here"),
      shiny::p("Enter all eight mix inputs and select a target strength, then choose Predict.")))
    p <- z$prediction; a <- z$assessment
    shiny::div(class=paste("result-card",a$code),
      shiny::h2(paste0(round(p$prediction,2)," MPa")),
      shiny::p("Central prediction (median of predictive draws)"),
      shiny::fluidRow(
        shiny::column(4,shiny::strong("Lower bound"),shiny::h4(paste(round(p$lower,2),"MPa"))),
        shiny::column(4,shiny::strong("Upper bound"),shiny::h4(paste(round(p$upper,2),"MPa"))),
        shiny::column(4,shiny::strong("Interval width"),shiny::h4(paste(round(p$width,2),"MPa")))
      ),
      shiny::p("95% predictive interval"),
      shiny::div(class="assessment",shiny::strong(a$label),shiny::p(a$message))
    )
  })

  output$plain_explanation <- shiny::renderUI({
    z <- result()
    if(is.null(z)) return(shiny::p("No prediction has been calculated yet."))
    p <- z$prediction
    shiny::tagList(
      shiny::p(sprintf("The model estimates a central strength of %.1f MPa for this mix. Its adjusted 95%% predictive interval is %.1f to %.1f MPa. Your selected target is %.1f MPa.",
        p$prediction,p$lower,p$upper,z$target)),
      shiny::p(z$assessment$message),
      if(length(z$warnings)) shiny::div(class="notice notice-warning",
        shiny::strong("Training-domain warning"),
        shiny::tags$ul(lapply(z$warnings,shiny::tags$li))),
      shiny::p(class="text-muted small",
        "This is preliminary model-based screening only. Confirm the result with laboratory testing.")
    )
  })

  output$interval_plot <- plotly::renderPlotly({
    z <- result()
    if(is.null(z)) return(plotly::plotly_empty())
    p <- z$prediction
    cols <- switch(z$assessment$colour,success="#2D6A4F",
      warning="#B7791F",danger="#B42318")
    g <- ggplot2::ggplot(data.frame(x=1),ggplot2::aes(x=x)) +
      ggplot2::geom_segment(ggplot2::aes(x=1,xend=1,y=p$lower,yend=p$upper),
        linewidth=3,colour=cols,lineend="round") +
      ggplot2::geom_point(ggplot2::aes(y=p$prediction),size=5,colour="#183B56") +
      ggplot2::geom_hline(yintercept=z$target,linetype="dashed",
        colour="#D97706",linewidth=1) +
      ggplot2::scale_x_continuous(NULL,breaks=NULL) +
      ggplot2::labs(y="Strength (MPa)",title="Predictive interval and target") +
      ggplot2::theme_minimal(base_size=13)
    plotly::ggplotly(g)
  })

  output$importance_plot <- shiny::renderPlot({
    if(is.null(model)) return(NULL)
    d <- model$importance[order(model$importance$RelativeInclusion),]
    graphics::par(mar=c(5,12,2,1))
    graphics::barplot(d$RelativeInclusion,names.arg=d$Variable,horiz=TRUE,
      las=1,col="#477B91",xlab="Relative tree inclusion")
  })

  output$validation_status <- shiny::renderUI({
    if(is.null(model)) return(shiny::div(class="notice notice-warning",
      "Validation metrics are unavailable until the BART model is trained."))
    shiny::div(class="notice notice-success",
      shiny::strong("Held-out evaluation available."),
      paste("Unique observations:",model$metadata$n_unique,
        "| Exact duplicates removed:",model$metadata$n_duplicates_removed,
        "| Training / calibration / test:",model$metadata$n_train,"/",
        model$metadata$n_calibration,"/",model$metadata$n_test))
  })
  output$validation_metrics <- shiny::renderTable({
    if(is.null(model)) return(NULL)
    model$metadata$test_metrics
  },digits=3)
  output$group_metrics <- shiny::renderTable({
    if(is.null(model)) return(NULL)
    model$metadata$coverage_by_strength
  },digits=3)

  history_data <- shiny::reactive({
    if(!file.exists(history_file)) return(NULL)
    tryCatch(utils::read.csv(history_file,check.names=FALSE),
      error=function(e)NULL)
  })
  output$history_table <- shiny::renderTable(history_data(),digits=2)
  shiny::observeEvent(input$refresh_history,{history_data()})


  output$lab_linked_prediction <- shiny::renderUI({
    z <- result()
    if(is.null(z)) return(shiny::div(class="notice notice-warning",
      "First create a prediction in the Mix Calculator. The lab record will be linked to that latest prediction."))
    shiny::div(class="notice",
      shiny::strong(paste0(round(z$prediction$prediction,2)," MPa predicted")),
      shiny::p(paste("95% interval:",round(z$prediction$lower,2),"to",
        round(z$prediction$upper,2),"MPa | Target:",z$target,"MPa")))
  })
  lab_file <- file.path(project_root,"data","lab_validation_records.csv")
  shiny::observeEvent(input$save_lab_validation,{
    z <- result()
    if(is.null(z)) {
      shiny::showNotification("Create a prediction before recording a laboratory result.",type="error")
      return()
    }
    tryCatch({
      mix_id <- trimws(input$lab_mix_id)
      material_source <- trimws(input$lab_material_source)
      actual <- input$lab_actual_strength
      test_age <- input$lab_test_age
      if(!nzchar(mix_id) || !nzchar(material_source))
        stop("Enter both a mix identifier and material source.")
      if(length(actual)!=1L || !is.finite(actual) || actual<0)
        stop("Enter a valid non-negative laboratory strength.")
      if(length(test_age)!=1L || !is.finite(test_age) || test_age<1 || test_age>365)
        stop("Testing age must be between 1 and 365 days.")
      row <- data.frame(
        RecordedAt=as.character(Sys.time()),MixID=mix_id,MaterialSource=material_source,
        PredictionDate=z$created,PredictionAgeDays=z$inputs[["Age"]],
        TestingAgeDays=test_age,TargetMPa=z$target,
        PredictedMPa=z$prediction$prediction,Lower95MPa=z$prediction$lower,
        Upper95MPa=z$prediction$upper,ActualMPa=actual,
        PredictionErrorMPa=actual-z$prediction$prediction,
        AbsoluteErrorMPa=abs(actual-z$prediction$prediction),
        ActualWithinInterval=(actual>=z$prediction$lower && actual<=z$prediction$upper),
        Notes=if(is.null(input$lab_notes)) "" else input$lab_notes,
        check.names=FALSE)
      if(file.exists(lab_file))
        utils::write.table(row,lab_file,sep=",",row.names=FALSE,col.names=FALSE,append=TRUE)
      else utils::write.csv(row,lab_file,row.names=FALSE)
      shiny::showNotification("Laboratory comparison saved locally.",type="message")
    },error=function(e) shiny::showNotification(conditionMessage(e),type="error"))
  })
  output$lab_validation_table <- shiny::renderTable({
    if(!file.exists(lab_file)) return(NULL)
    tryCatch(utils::read.csv(lab_file,check.names=FALSE),error=function(e)NULL)
  },digits=2)
\n  output$download_report <- shiny::downloadHandler(
    filename=function() paste0("ConcreteWise_report_",
      format(Sys.Date(),"%Y%m%d"),".pdf"),
    content=function(file) {
      z <- result()
      shiny::req(z)
      generate_prediction_pdf(file,z$inputs,z$target,z$prediction,
        z$assessment,model$metadata)
    }
  )
}
