clear all; clc; close all;

% Load the audio file
[audio_signal, Fs] = audioread('the_box.wav');

% First perform 3-bit quantization for comparison
bit_depth_3 = 3;
levels_3 = 2^bit_depth_3;

% Scale the signal between 0 and 1 (3-bit)
signal_min = min(audio_signal);
signal_max = max(audio_signal);
scaled_signal_3 = (audio_signal - signal_min) / (signal_max - signal_min);

% Perform 3-bit uniform quantization
step_size_3 = 1 / (levels_3 - 1);
quantized_signal_3 = round(scaled_signal_3/step_size_3)*step_size_3;
final_quantized_3 = quantized_signal_3 * (signal_max - signal_min) + signal_min;

% Calculate 3-bit quantization error metrics
quant_error_3 = audio_signal - final_quantized_3;
max_error_3 = max(abs(quant_error_3));
mse_3 = mean(quant_error_3.^2);
rmse_3 = sqrt(mse_3);
snr_quant_3 = 10 * log10(mean(audio_signal.^2)/mse_3);

% Now perform 5-bit quantization (original)
bit_depth = 5;
levels = 2^bit_depth;

% Scale the signal between 0 and 1 (5-bit)
scaled_signal = (audio_signal - signal_min) / (signal_max - signal_min);

% Perform 5-bit uniform quantization
step_size = 1 / (levels - 1);
quantized_signal = round(scaled_signal/step_size)*step_size;
final_quantized = quantized_signal * (signal_max - signal_min) + signal_min;

% Calculate 5-bit quantization error metrics
quant_error = audio_signal - final_quantized;
max_error = max(abs(quant_error));
mse = mean(quant_error.^2);
rmse = sqrt(mse);
snr_quant = 10 * log10(mean(audio_signal.^2)/mse);

% Display comparison of quantization error metrics
fprintf('3-bit Quantization Error Metrics:\n');
fprintf('Maximum Error: %f\n', max_error_3);
fprintf('Mean Square Error: %f\n', mse_3);
fprintf('Root Mean Square Error: %f\n', rmse_3);
fprintf('Signal-to-Quantization-Noise Ratio: %f dB\n\n', snr_quant_3);

fprintf('5-bit Quantization Error Metrics:\n');
fprintf('Maximum Error: %f\n', max_error);
fprintf('Mean Square Error: %f\n', mse);
fprintf('Root Mean Square Error: %f\n', rmse);
fprintf('Signal-to-Quantization-Noise Ratio: %f dB\n', snr_quant);

% Plot comparison of quantization errors
figure;
subplot(3,2,1);
plot(audio_signal(1:1000), 'b');
hold on;
plot(final_quantized_3(1:1000), 'r');
title('Original vs 3-bit Quantized Signal');
legend('Original', 'Quantized');
xlabel('Sample');
ylabel('Amplitude');

subplot(3,2,2);
plot(audio_signal(1:1000), 'b');
hold on;
plot(final_quantized(1:1000), 'r');
title('Original vs 5-bit Quantized Signal');
legend('Original', 'Quantized');
xlabel('Sample');
ylabel('Amplitude');

subplot(3,2,3);
plot(quant_error_3(1:1000));
title('3-bit Quantization Error');
xlabel('Sample');
ylabel('Error Amplitude');

subplot(3,2,4);
plot(quant_error(1:1000));
title('5-bit Quantization Error');
xlabel('Sample');
ylabel('Error Amplitude');

subplot(3,2,5);
histogram(quant_error_3, 50, 'Normalization', 'probability');
title('3-bit Error Distribution');
xlabel('Error Value');
ylabel('Probability');

subplot(3,2,6);
histogram(quant_error, 50, 'Normalization', 'probability');
title('5-bit Error Distribution');
xlabel('Error Value');
ylabel('Probability');

% Create binary representation matrix
level_indices = round(scaled_signal * (levels - 1));
binary_matrix = zeros(length(audio_signal), bit_depth);
for i = 1:length(audio_signal)
    binary_matrix(i,:) = de2bi(level_indices(i), bit_depth, 'left-msb');
end

% Modified BFSK Modulation parameters
f1 = 2000;    % Increased frequency for bit 1 (Hz)
f2 = 4000;    % Increased frequency for bit 0 (Hz)
samples_per_bit = 50;  % Add more samples per bit for better resolution
Fs_mod = 44100;  % Keep same sampling frequency

% Reshape binary data for oversampling
binary_expanded = zeros(length(audio_signal) * samples_per_bit, bit_depth);
for bit_pos = 1:bit_depth
    temp = repelem(binary_matrix(:, bit_pos), samples_per_bit);
    binary_expanded(:, bit_pos) = temp;
end

% Adjust time vector for new sample rate
t = (0:(length(binary_expanded)-1))/Fs_mod;

% Modified BFSK modulation
bfsk_modulated = zeros(bit_depth, length(binary_expanded));
for bit_pos = 1:bit_depth
    bits = binary_expanded(:,bit_pos);
    % Add amplitude shaping to reduce transitions
    shaped_signal = cos(2*pi*t .* (f1*bits' + f2*(1-bits')));
    % Apply Hamming window for smoother transitions
    window_len = samples_per_bit;
    for i = 1:length(shaped_signal)/window_len
        idx = (i-1)*window_len + 1 : i*window_len;
        shaped_signal(idx) = shaped_signal(idx) .* hamming(window_len)';
    end
    bfsk_modulated(bit_pos,:) = shaped_signal;
end

% Combine all bit positions
combined_bfsk = sum(bfsk_modulated, 1);

% Add Gaussian Noise
SNR_dB = 20;
signal_power = mean(abs(combined_bfsk).^2);
noise_power = signal_power / (10^(SNR_dB/10));
noise = sqrt(noise_power) * randn(size(combined_bfsk));
noisy_signal = combined_bfsk + noise;

% BFSK Demodulation
demodulated_bits = zeros(size(binary_matrix));

% Improved demodulation
for bit_pos = 1:bit_depth
    rx_signal = bfsk_modulated(bit_pos,:) + sqrt(noise_power) * randn(size(bfsk_modulated(bit_pos,:)));
    
    % Use bandpass filters instead of simple correlation
    [b1, a1] = butter(4, [f1-100 f1+100]/(Fs_mod/2), 'bandpass');
    [b2, a2] = butter(4, [f2-100 f2+100]/(Fs_mod/2), 'bandpass');
    
    filtered1 = filter(b1, a1, rx_signal);
    filtered2 = filter(b2, a2, rx_signal);
    
    % Energy detection with improved window
    window_size = samples_per_bit;
    energy1 = movmean(filtered1.^2, window_size);
    energy2 = movmean(filtered2.^2, window_size);
    
    % Downsample back to original rate
    energy1_down = downsample(energy1, samples_per_bit);
    energy2_down = downsample(energy2, samples_per_bit);
    
    % Decision with hysteresis
    threshold = 0.1; % Hysteresis threshold
    demodulated_bits(:,bit_pos) = (energy1_down > energy2_down + threshold)';
end

% Add error correction before reconstruction
for i = 1:size(demodulated_bits,1)-1
    % Simple error correction: check for impossible transitions
    if i > 1 && i < size(demodulated_bits,1)
        for j = 1:bit_depth
            if demodulated_bits(i-1,j) == demodulated_bits(i+1,j) && ...
               demodulated_bits(i,j) ~= demodulated_bits(i-1,j)
                demodulated_bits(i,j) = demodulated_bits(i-1,j);
            end
        end
    end
end

% Convert demodulated bits back to audio
demod_level_indices = zeros(length(audio_signal), 1);
for i = 1:length(audio_signal)
    demod_level_indices(i) = bi2de(demodulated_bits(i,:), 'left-msb');
end

% Reconstruct audio signal
demod_scaled_signal = demod_level_indices / (levels - 1);
demod_audio = demod_scaled_signal * (signal_max - signal_min) + signal_min;

% Add smoothing to the final audio reconstruction
window_len = 3;  % Small window for smoothing
demod_audio = movmean(demod_audio, window_len);

% Calculate BER
errors = sum(sum(demodulated_bits ~= binary_matrix));
total_bits = numel(binary_matrix);
BER = errors/total_bits;

% Plotting
figure;
subplot(4,1,1);
plot(t(1:500), combined_bfsk(1:500));
title('Original BFSK Signal');
xlabel('Time (s)');
ylabel('Amplitude');

subplot(4,1,2);
plot(t(1:500), noisy_signal(1:500));
title(['Noisy BFSK Signal (SNR = ' num2str(SNR_dB) ' dB)']);
xlabel('Time (s)');
ylabel('Amplitude');

subplot(4,1,3);
plot(audio_signal(1:1000));
title('Original Audio Signal');
xlabel('Sample');
ylabel('Amplitude');

subplot(4,1,4);
plot(demod_audio(1:1000));
title('Reconstructed Audio After BFSK Demodulation');
xlabel('Sample');
ylabel('Amplitude');

% Display BER
fprintf('Bit Error Rate: %f\n', BER);

% Play the signals
disp('Playing Original Audio...');
sound(audio_signal, Fs);
pause(length(audio_signal)/Fs + 0.5);

disp('Playing Reconstructed Audio...');
sound(demod_audio, Fs);

% Save results
save('bfsk_results.mat', 'demodulated_bits', 'BER', 'SNR_dB', 'demod_audio');
audiowrite('bfsk_reconstructed_audio.wav', demod_audio, Fs); 