% Advanced model selection for predicting NFL team wins

clear; clc; close all;

% --- Load data ---
nfl_data = readtable('team_combine_averages_with_wins_and_age_2017_to_2022_cleaned.csv');

% Compute speed (yards/sec)
nfl_data.Speed = 40 ./ nfl_data.Avg_40yd;

% Define predictors and response
X = [nfl_data.Avg_Age, nfl_data.Avg_Weight_lb, nfl_data.Avg_Height_in, nfl_data.Speed];
Y = nfl_data.Wins;

% Predictor names
varNames = {'Avg_Age', 'Avg_Weight_lb', 'Avg_Height_in', 'Speed'};

% --- Normalize predictors ---
[Xnorm, mu, sigma] = zscore(X);

%% --- 5-Fold Cross-Validation for Boosted Ensemble ---
rng(42); % reproducible results
k = 5;
cv = cvpartition(height(nfl_data), 'KFold', k);

rmseBoost_all = zeros(k,1);

%Uses Machine learning package 
for fold = 1:k
    trainIdx = training(cv, fold);
    testIdx  = test(cv, fold);

    Xtrain = Xnorm(trainIdx, :);
    Ytrain = Y(trainIdx);
    Xtest  = Xnorm(testIdx, :);
    Ytest  = Y(testIdx);

    % --- Train boosted ensemble on this fold ---
    mdlBoost = fitrensemble(Xtrain, Ytrain, ...
        'Method', 'LSBoost', ...
        'NumLearningCycles', 300, ...
        'LearnRate', 0.05, ...
        'PredictorNames', varNames);

    % --- Predict and evaluate ---
    Ypred = predict(mdlBoost, Xtest);
    rmseBoost_all(fold) = sqrt(mean((Ypred - Ytest).^2));

    fprintf('Fold %d RMSE: %.3f\n', fold, rmseBoost_all(fold));
end

%% --- Average cross-validated RMSE ---
rmseBoost_mean = mean(rmseBoost_all);
rmseBoost_std  = std(rmseBoost_all);
fprintf('\nBoosted Ensemble (5-fold) RMSE = %.3f ± %.3f\n', rmseBoost_mean, rmseBoost_std);

%% --- Retrain final model on all data ---
bestModelName = 'Boosted Ensemble';
bestModel = fitrensemble(Xnorm, Y, ...
    'Method', 'LSBoost', ...
    'NumLearningCycles', 300, ...
    'LearnRate', 0.05, ...
    'PredictorNames', varNames);

inputTblTest = array2table(Xnorm, 'VariableNames', varNames);

%% --- Bias Correction ---
YpredBest = predict(bestModel, inputTblTest);  % Predict on ALL training data
bias = mean(Y - YpredBest);  % positive if underpredicting

fprintf('\nBest model selected: %s (RMSE = %.3f after bias correction)\n', ...
    bestModelName, sqrt(mean((YpredBest + bias - Y).^2)));



% Store bias correction and normalization parameters
modelInfo.mu = mu;
modelInfo.sigma = sigma;
modelInfo.bias = bias;
modelInfo.varNames = varNames;
modelInfo.bestModelName = bestModelName;

%% --- Save everything ---
save('best_win_model_v2.mat', 'bestModel', 'modelInfo');


%% --- Plot results ---
figure;
scatter(Y, YpredBest + bias, 60, 'filled');
xlabel('Actual Wins');
ylabel('Predicted Wins (Bias Corrected)');
title('Boosted Ensemble (Trained on All Data)');
grid on;
refline(1,0);


function expectedWins = predictWins_v2(avgAge, avgWeight, avgHeight, avgSpeed)
% predictWins_v2 - Predicts expected wins using the best model (v2)
%
% Inputs:
%   avgAge    - Average age (years)
%   avgWeight - Average weight (lbs)
%   avgHeight - Average height (inches)
%   avgSpeed  - Average speed (yards/sec)
%
% Output:
%   expectedWins - Predicted number of wins (bias-corrected)

    load('best_win_model_v2.mat', 'bestModel', 'modelInfo');

    % Create input and normalize
    X = [avgAge, avgWeight, avgHeight, avgSpeed];
    Xnorm = (X - modelInfo.mu) ./ modelInfo.sigma;

    inputTbl = array2table(Xnorm, 'VariableNames', modelInfo.varNames);

    % Predict and apply bias correction
    predicted = predict(bestModel, inputTbl);
    expectedWins = predicted + modelInfo.bias;

    % Print if called directly
    if nargout == 0
        fprintf('Predicted Wins (using %s model): %.2f\n', ...
            modelInfo.bestModelName, expectedWins);
    end
end


% premier_league_to_nfl_rankings_from_csv.m
% Predicts "expected NFL wins" for Premier League teams based on their
% average physical attributes and FIFA pace scores.

%% Create linear model converting FIFA pace to average speed in 40yd dash
pace = [87,85,92,85,90,34,61,45,32,36];
speed = [8.79,8.71,8.71,8.7,8.69,7.34,7.44,7.46,7.47,7.51];
pace_to_speed = fitlm(pace, speed);

%% --- Load Premier League data ---
prem_data = readtable("Durhack stats for abbey.xlsx");

disp('Loaded data:');
disp(head(prem_data));

% Find which column corresponds to Avg_Weight_lb in modelInfo
weightIdx = find(strcmp(modelInfo.varNames, 'Avg_Weight_lb'));

% Compute PL mean (before change)
pl_mean_before = mean(prem_data.AverageWeight_Ib, 'omitnan');

% NFL training mean for weight
nfl_mean_weight = modelInfo.mu(weightIdx);

% Compute shift (positive => add to PL weights)
shift = nfl_mean_weight - pl_mean_before;

fprintf('Shifting Premier League weights by %.3f lb (NFL mean: %.3f, PL mean before: %.3f)\n', ...
shift, nfl_mean_weight, pl_mean_before);

% Apply shift
prem_data.AverageWeight_Ib = prem_data.AverageWeight_Ib + shift;

% Print new PL mean for verification
pl_mean_after = mean(prem_data.AverageWeight_Ib, 'omitnan');
fprintf('PL mean weight after shift: %.3f (should equal NFL mean: %.3f)\n', pl_mean_after, nfl_mean_weight);
% Check column names and show preview


%% --- Convert FIFA pace → speed (yards/sec) using regression model ---
prem_data.Speed = predict(pace_to_speed, prem_data.AveragePace);

%% --- Compute expected wins for each team ---
nTeams = height(prem_data);
expected_wins = zeros(nTeams, 1);

for i = 1:nTeams
    % Extract predictor values
    avgAge    = prem_data.AverageAge(i);
    avgWeight = prem_data.AverageWeight_Ib(i);
    avgHeight = prem_data.AverageHeight_Inch(i);
    avgSpeed  = prem_data.Speed(i);

    % Normalize predictors to match NFL model training
    X = [avgAge, avgWeight, avgHeight, avgSpeed];
    Xnorm = (X - modelInfo.mu) ./ modelInfo.sigma;

    % Build input table (fitlm needs variable names)
    inputTbl = array2table(Xnorm, 'VariableNames', modelInfo.varNames);

    % Predict and apply bias correction
    pred = predict(bestModel, inputTbl);
    expected_wins(i) = pred + modelInfo.bias;


end

%% --- Rank teams by predicted wins ---
[predWinsSorted, idx] = sort(expected_wins, 'descend');
sortedTeams = prem_data.Team(idx);

%% --- Create results table ---
results = table(sortedTeams, predWinsSorted, ...
    'VariableNames', {'Team', 'Expected_Wins'});

%% --- Display results ---
disp('Premier League Teams ranked by expected NFL performance:');
disp(results);

figure('Name','Premier League Teams Ranked by Expected NFL Wins');
barh(predWinsSorted(end:-1:1));
yticks(1:nTeams);
yticklabels(sortedTeams(end:-1:1));
xlabel('Expected Wins (NFL Model)');
ylabel('Premier League Team');
title('Premier League Teams Ranked by Expected NFL Wins');
grid on;