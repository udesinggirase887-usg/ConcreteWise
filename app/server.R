server <- function(input, output, session) {
  candidates <- unique(c(getwd(),normalizePath(file.path(getwd(),".."),mustWork=FALSE),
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
  result <- reactiveVal(NULL)
  history_file <- file.path(project_root,"data","prediction_history.csv")
  observeEvent(input$go_calculator, updateNavbarPage(session,"main_nav","calculator"))
  output$model_status <- renderUI({
    if (is.null(model)) div(class="notice notice-warning",
      strong("Prediction engine not configured."),
      p("No trained BART model was found. Run scripts/train_bart_model.R first. No placeholder prediction will be shown."))
    else div(class="notice notice-success",
      strong("BART model loaded."),
      p(paste(model$metadata$ntree,"trees ·",model$metadata$nskip,"burn-in sweeps ·",
              model$metadata$ndpost,"posterior draws")))
  })
  target_value <- reactive({
    if (identical(input$target_preset,"custom")) input$target_custom
    else suppressWarnings(as.numeric(input$target_preset))
  })
  mix_values <- reactive({
    vals <- lapply(concrete_predictors,function(nm) input[[nm]])
    names(vals) <- concrete_predictors
    vals
  })
  observeEvent(input$predict_btn, {
    result(NULL)
    tryCatch({
      target <- target_value()
      if (length(target)!=1L || !is.finite(target) || target<=0)
        stop("Enter a valid positive target strength in MPa.")
      checked <- validate_mix_inputs(mix_values(),if(!is.null(model)) model$domain else NULL)
      if (is.null(model)) stop("Prediction engine is not configured. Run scripts/train_bart_model.R first.")
      pred <- predict_concrete_strength(model,checked$values)
      assess <- assess_target(pred$lower,pred$upper,target)
      obj <- list(inputs=checked$values,target=target,prediction=pred,
                  assessment=assess,warnings=checked$warnings,
                  created=as.character(Sys.time()))
      result(obj)
      row <- data.frame(Timestamp=obj$created,as.list(checked$values),
        Target=target,Predicted=pred$prediction,Lower95=pred$lower,Upper95=pred$upper,
        Assessment=assess$label,check.names=FALSE)
      dir.create(file.path(project_root,"data"),showWarnings=FALSE)
      if (file.exists(history_file)) utils::write.table(row,history_file,sep=",",
        row.names=FALSE,col.names=FALSE,append=TRUE)
      else utils::write.csv(row,history_file,row.names=FALSE)
    },error=function(e) showNotification(conditionMessage(e),type="error",duration=10))
  })
  output$prediction_summary <- renderUI({
    z <- result()
    if (is.null(z)) return(div(class="empty-state",
      h4("Your prediction will appear here"),
      p("Enter all eight mix inputs and select a target strength, then choose Predict.")))
    p <- z$prediction; a <- z$assessment
    div(class=paste("result-card",a$code),
      h2(paste0(round(p$prediction,2)," MPa")),
      p("Expected concrete strength (posterior mean)"),
      fluidRow(
        column(4,strong("Lower bound"),h4(paste(round(p$lower,2),"MPa"))),
        column(4,strong("Upper bound"),h4(paste(round(p$upper,2),"MPa"))),
        column(4,strong("Interval width"),h4(paste(round(p$width,2),"MPa")))
      ),
      p("95% predictive interval"),
      div(class="assessment",strong(a$label),p(a$message))
    )
  })
  output$plain_explanation <- renderUI({
    z <- result()
    if (is.null(z)) return(p("No prediction has been calculated yet."))
    p <- z$prediction
    tagList(
      p(sprintf("The model estimates approximately %.1f MPa for this mix. Its adjusted 95%% predictive interval is %.1f to %.1f MPa. Your selected target is %.1f MPa.",
        p$prediction,p$lower,p$upper,z$target)),
      p(z$assessment$message),
      if(length(z$warnings)) div(class="notice notice-warning",
        strong("Training-domain warning"),tags$ul(lapply(z$warnings,tags$li))),
      p(class="text-muted small","This is preliminary model-based screening only. Confirm the result with laboratory testing.")
    )
  })
  output$interval_plot <- renderPlotly({
    z <- result()
    if (is.null(z)) return(plotly_empty())
    p <- z$prediction
    cols <- switch(z$assessment$colour,success="#2D6A4F",warning="#B7791F",danger="#B42318")
    g <- ggplot2::ggplot(data.frame(x=1),ggplot2::aes(x=x)) +
      ggplot2::geom_segment(ggplot2::aes(x=1,xend=1,y=p$lower,yend=p$upper),
        linewidth=3,colour=cols,lineend="round") +
      ggplot2::geom_point(ggplot2::aes(y=p$prediction),size=5,colour="#183B56") +
      ggplot2::geom_hline(yintercept=z$target,linetype="dashed",colour="#D97706",linewidth=1) +
      ggplot2::scale_x_continuous(NULL,breaks=NULL) +
      ggplot2::labs(y="Strength (MPa)",title="Predictive interval and target") +
      ggplot2::theme_minimal(base_size=13)
    plotly::ggplotly(g)
  })
  output$importance_plot <- renderPlot({
    if(is.null(model)) return(NULL)
    d <- model$importance
    d <- d[order(d$RelativeInclusion),]
    graphics::par(mar=c(5,12,2,1))
    graphics::barplot(d$RelativeInclusion,names.arg=d$Variable,horiz=TRUE,las=1,
      col="#477B91",xlab="Relative tree inclusion")
  })
  output$validation_status <- renderUI({
    if(is.null(model)) return(div(class="notice notice-warning",
      "Validation metrics are unavailable until the BART model is trained."))
    div(class="notice notice-success",
      strong("Held-out evaluation available."),
      paste("Unique observations:",model$metadata$n_unique,
        "| Exact duplicates removed:",model$metadata$n_duplicates_removed,
        "| Training / calibration / test:",model$metadata$n_train,"/",
        model$metadata$n_calibration,"/",model$metadata$n_test))
  })
  output$validation_metrics <- renderTable({
    if(is.null(model)) return(NULL)
    m <- model$metadata$test_metrics
    if(is.null(m)) return(NULL)
    m
  },digits=3)
  output$group_metrics <- renderTable({
    f <- "outputs_model_coverage_by_strength.csv"
    if(!file.exists(f)) return(NULL)
    utils::read.csv(f)
  },digits=3)
  history_data <- reactive({
    if(!file.exists(history_file)) return(NULL)
    tryCatch(utils::read.csv(history_file,check.names=FALSE),error=function(e)NULL)
  })
  output$history_table <- renderTable(history_data(),digits=2)
  observeEvent(input$refresh_history,{})
  output$download_report <- downloadHandler(
    filename=function() paste0("ConcreteWise_report_",format(Sys.Date(),"%Y%m%d"),".pdf"),
    content=function(file) {
      z <- result()
      req(z)
      generate_prediction_pdf(file,z$inputs,z$target,z$prediction,z$assessment,model$metadata)
    }
  )
}
