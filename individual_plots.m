% plot_team_stats.m
% Load data, compute average speed, and plot wins vs physical metrics

% Clear workspace and command window
clear; clc; close all;

% Read the CSV file
nfl_data = readtable("team_combine_averages_with_wins_and_age_2017_to_2022_cleaned.csv");

% Display the first few rows to verify
disp(head(nfl_data));

% Compute average speed (yards per second)
nfl_data.Speed = 40 ./ nfl_data.Avg_40yd;

% Create figure
figure('Name','Team Wins vs Physical Metrics','NumberTitle','off');

% Plot Wins vs Avg Height
subplot(2,2,1);
scatter(nfl_data.Avg_Height_in, nfl_data.Wins, 'filled');
xlabel('Average Height (inches)');
ylabel('Wins');
title('Wins vs Avg Height');
grid on;

% Plot Wins vs Avg Weight
subplot(2,2,2);
scatter(nfl_data.Avg_Weight_lb, nfl_data.Wins, 'filled');
xlabel('Average Weight (lbs)');
ylabel('Wins');
title('Wins vs Avg Weight');
grid on;

% Plot Wins vs Avg Age
subplot(2,2,3);
scatter(nfl_data.Avg_Age, nfl_data.Wins, 'filled');
xlabel('Average Age (years)');
ylabel('Wins');
title('Wins vs Avg Age');
grid on;

% Plot Wins vs Calculated Speed
subplot(2,2,4);
scatter(nfl_data.Speed, nfl_data.Wins, 'filled');
xlabel('Speed (yards/sec)');
ylabel('Wins');
title('Wins vs Speed');
grid on;

% Optional: Adjust layout
sgtitle('Team Wins vs Physical Attributes (2021-2022)');





