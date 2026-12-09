require 'roda'
require 'json'
require 'net/http'
require 'uri'
require 'zlib'
require 'stringio'
require 'securerandom'

class ScrubberApp < Roda
  plugin :json
  plugin :json_parser
  plugin :all_verbs

  # Load scrub keys from JSON file
  def self.load_scrub_keys
    scrub_keys_file = '/app/scrub_keys.json'
    if File.exist?(scrub_keys_file)
      json_data = JSON.parse(File.read(scrub_keys_file))
      json_data['keys'] || []
    else
      []
    end
  rescue JSON::ParserError, StandardError
    []
  end

  SCRUB_KEYS = %w[
    ignoreFromNlp
  ].freeze

  CUSTOM_SCRUB_KEYS = load_scrub_keys.freeze

  ALL_SCRUB_KEYS = (SCRUB_KEYS + CUSTOM_SCRUB_KEYS).uniq.freeze

  # Configure your backend service
  BACKEND_HOST = ENV['BACKEND_HOST'] || 'es-master'
  BACKEND_PORT = ENV['BACKEND_PORT'] || '9200'
  BACKEND_URL = "http://#{BACKEND_HOST}:#{BACKEND_PORT}"

  # Configure HTTP method for upstream requests (GET or POST)
  UPSTREAM_METHOD = ENV['UPSTREAM_METHOD']&.upcase || 'POST'

  # Helper method to generate structured log messages with UUID
  def log(uuid, level, message, details = {})
    timestamp = Time.now.strftime('%Y-%m-%d %H:%M:%S.%3N')
    log_entry = "[#{timestamp}] [#{uuid}] [#{level}] #{message}"
    log_entry += " | #{details.map { |k, v| "#{k}=#{v}" }.join(' ')}" unless details.empty?
    puts log_entry
  end

  # Normalize Elasticsearch hits.total format for volto-globalsearch compatibility
  # See: https://github.com/eea/volto-globalsearch/blob/master/src/config/healthcheck.js#L277
  def normalize_hits_total(hits, uuid)
    return unless hits.is_a?(Hash)

    # Normalize total field - support both old (number) and new (object) formats
    if hits['total'].is_a?(Numeric)
      # Old ES format: {"total": 123} -> {"total": {"value": 123}}
      total_value = hits['total']
      hits['total'] = { 'value' => total_value, 'relation' => 'eq' }
      log(uuid, 'DEBUG', 'Normalized hits.total format', old_value: total_value)
    elsif hits['total'].is_a?(Hash) && !hits['total']['value']
      # Missing value field
      hits['total']['value'] = 0
      log(uuid, 'WARN', 'Added missing hits.total.value field')
    end

    # Ensure hits array exists
    hits['hits'] ||= []
  end

  def decompress_if_gzipped(body, encoding, uuid = nil)
    return body unless encoding&.include?('gzip')

    Zlib::GzipReader.new(StringIO.new(body)).read
  rescue Zlib::GzipFile::Error, Zlib::DataError => e
    # Content-Encoding says gzip but data is not gzipped or corrupted
    log(uuid, 'WARN', 'Gzip decompression failed, using raw body', error: e.message) if uuid
    body
  rescue StandardError => e
    log(uuid, 'WARN', 'Unexpected decompression error', error: e.message) if uuid
    body
  end

  def scrub_data(data, is_root = true)
    extracted_index = nil

    case data
    when Hash
      if is_root
        # Extract and remove "index" key (only at root level)
        extracted_index = data.delete('index') if data.key?('index')

        # Transform "source" key to "_source" (only at root level)
        data['_source'] = data.delete('source') if data.key?('source')

        # Remove "params" key entirely (only at root level)
        data.delete('params') if data.key?('params')
      end

      # Recursively process nested objects and arrays
      data.each do |key, value|
        if value.is_a?(Hash) || value.is_a?(Array)
          processed_value, = scrub_data(value, false) # Pass false for nested calls
          data[key] = processed_value
        end
      end

      # Remove keys from custom scrub keys file at ALL levels (including this level)
      ALL_SCRUB_KEYS.each do |scrub_key|
        data.delete(scrub_key) if data.key?(scrub_key)
      end
    when Array
      data.each_with_index do |item, index|
        if item.is_a?(Hash) || item.is_a?(Array)
          processed_item, = scrub_data(item, false) # Pass false for nested calls
          data[index] = processed_item
        end
      end
    end

    [data, extracted_index]
  end

  def simple_proxy_forward(r, backend_url, uuid)
    # Simple proxy forwarding for es_internal hosts - no scrubbing or transformation
    log(uuid, 'INFO', 'Starting simple proxy forward', mode: 'simple_proxy')

    # Read request body without any processing
    r.body.rewind
    body_content = r.body.read

    # Build URI using original path and query string
    uri = if backend_url
            URI("#{backend_url}#{r.path}")
          else
            URI("#{BACKEND_URL}#{r.path}")
          end
    uri.query = r.query_string unless r.query_string.empty?

    referer = r.get_header('HTTP_REFERER') || 'none'
    log(uuid, 'DEBUG', 'Request details',
        method: r.request_method,
        uri: uri.to_s,
        referer: referer,
        body_size: body_content&.bytesize || 0)

    http = Net::HTTP.new(uri.host, uri.port)

    # Use the same HTTP method as the incoming request
    request_class = case r.request_method.upcase
                    when 'GET' then Net::HTTP::Get
                    when 'POST' then Net::HTTP::Post
                    when 'PUT' then Net::HTTP::Put
                    when 'DELETE' then Net::HTTP::Delete
                    when 'PATCH' then Net::HTTP::Patch
                    when 'HEAD' then Net::HTTP::Head
                    when 'OPTIONS' then Net::HTTP::Options
                    else Net::HTTP::Get
                    end

    request = request_class.new(uri)

    # Copy all headers exactly as received
    r.env.each do |key, value|
      if key.start_with?('HTTP_')
        header_name = key[5..-1].split('_').map(&:capitalize).join('-')
        request[header_name] = value unless header_name == 'Host'
      end
    end

    # Copy request body exactly as received
    if body_content && !body_content.empty?
      request.body = body_content

      if backend_url
        # airflow_internal route only: preserve the client's real Content-Type
        # (multipart/form-data boundary, x-www-form-urlencoded, ...) so that
        # Airflow / Werkzeug can parse the form and find the csrf_token field.
        # Rack exposes it as CONTENT_TYPE (no HTTP_ prefix), so the header-copy
        # loop above never forwarded it, and forcing application/json broke every
        # Airflow write form ("Bad Request / The CSRF token is missing").
        client_content_type = r.get_header('CONTENT_TYPE')
        if client_content_type && !client_content_type.empty?
          request['Content-Type'] = client_content_type
          log(uuid, 'DEBUG', 'Preserved client Content-Type', content_type: client_content_type)
        elsif body_content.strip.start_with?('{', '[')
          request['Content-Type'] = 'application/json'
          log(uuid, 'DEBUG', 'Body identified as JSON')
        end
      else
        # es_internal route: unchanged legacy behaviour
        begin
          JSON.parse(request.body)
          request['Content-Type'] = 'application/json'
          log(uuid, 'DEBUG', 'Body identified as JSON')
        rescue JSON::ParserError
          log(uuid, 'DEBUG', 'Body is not JSON')
        end
      end

      request['Content-Length'] = request.body.bytesize.to_s
    end

    begin
      start_time = Time.now
      response = http.request(request)
      elapsed = ((Time.now - start_time) * 1000).round(2)

      # Store response body
      response_body = response.body

      log(uuid, 'INFO', 'Response received', status: response.code, elapsed_ms: elapsed,
                                             body_size: response_body&.bytesize || 0)

      # Decompress if gzipped
      content_encoding = response['content-encoding']
      readable_body = decompress_if_gzipped(response_body, content_encoding, uuid)

      if response.code.to_i >= 400
        log(uuid, 'ERROR', 'Error response from upstream', status: response.code, body: readable_body&.slice(0, 500))
      end

      # Set response status
      self.response.status = response.code.to_i

      # Copy response headers exactly
      response.each_header do |key, value|
        next if %w[content-length transfer-encoding connection].include?(key.downcase)

        self.response[key] = value
      end

      # Return the response body as-is
      response_body
    rescue StandardError => e
      log(uuid, 'ERROR', 'Exception during simple proxy', error: e.message, backtrace: e.backtrace.first(3).join(' | '))
      self.response.status = 502
      self.response['Content-Type'] = 'application/json'
      JSON.generate({ error: 'Bad Gateway', message: e.message })
    end
  end

  def proxy_request(r)
    # Generate UUID for request tracking
    uuid = SecureRandom.uuid[0..7]
    extracted_index = nil

    # Log incoming request with UUID
    host_header = r.get_header('HTTP_HOST') || r.get_header('HOST') || ''
    referer = r.get_header('HTTP_REFERER') || r.get_header('REFERER') || 'none'
    user_agent = r.get_header('HTTP_USER_AGENT') || 'none'
    client_ip = r.get_header('HTTP_X_FORWARDED_FOR') || r.get_header('REMOTE_ADDR') || 'unknown'

    log(uuid, 'INFO', 'Incoming request',
        method: r.request_method,
        path: r.path,
        host: host_header,
        referer: referer,
        client_ip: client_ip,
        user_agent: user_agent.slice(0, 100),
        query_size: r.query_string.bytesize)

    # Check if this is an es_internal host - if so, do simple proxy forwarding
    if host_header.start_with?('es_internal', 'airflow_internal')
      log(uuid, 'INFO', 'Routing decision', route: 'simple_proxy', host_type: host_header.split('_')[0])
      backend_url = if host_header.start_with?('airflow_internal')
                      'http://airflow-indexer-es8-airflow-indexer-es8-airflow-webserver:8080'
                    end
      return simple_proxy_forward(r, backend_url, uuid)
    end

    # For nlp_internal hosts (or others), continue with current scrubbing logic
    log(uuid, 'INFO', 'Routing decision', route: 'scrubbing_proxy', host_type: host_header.split('_')[0] || 'other')

    # Process request body for ALL HTTP methods and extract index
    r.body.rewind
    body_content = r.body.read

    # Log query string if present
    log(uuid, 'DEBUG', 'Query string', query: r.query_string) unless r.query_string.empty?

    # Log body details with preview
    if body_content.bytesize > 0
      body_preview = body_content.slice(0, 300)
      log(uuid, 'DEBUG', 'Request body', size: body_content.bytesize, preview: body_preview)
    else
      log(uuid, 'DEBUG', 'Request body', size: 0, note: 'empty')
    end

    # Check if it's JSON and needs scrubbing
    content_type = r.get_header('CONTENT_TYPE')
    if content_type&.include?('application/json') && !body_content.empty?
      begin
        json_data = JSON.parse(body_content)
        scrubbed_data, extracted_index = scrub_data(json_data)
        body_content = JSON.generate(scrubbed_data)
        log(uuid, 'DEBUG', 'Data scrubbed', extracted_index: extracted_index || 'none')
      rescue JSON::ParserError => e
        log(uuid, 'WARN', 'JSON parse failed', error: e.message)
      end
    end

    # Build URI with extracted index if available
    path = r.path
    if extracted_index == 'api'
      path = '/_search'
    elsif extracted_index && !extracted_index.empty?
      path = "/#{extracted_index}/_search"
    end

    uri = URI("#{BACKEND_URL}#{path}")

    # Handle query parameters - add JSON fields as URI query parameters
    query_params = []
    query_params << r.query_string unless r.query_string.empty?

    if body_content && !body_content.empty?
      # Convert JSON body to query parameters
      begin
        json_data = JSON.parse(body_content)
        json_data.each do |key, value|
          next unless value.is_a?(String) || value.is_a?(Numeric) || value.is_a?(TrueClass) || value.is_a?(FalseClass)

          encoded_key = URI.encode_www_form_component(key.to_s)
          encoded_value = URI.encode_www_form_component(value.to_s)
          query_params << "#{encoded_key}=#{encoded_value}"
        end
      rescue JSON::ParserError
        # If not JSON, add as raw query parameter
        encoded_body = URI.encode_www_form_component(body_content)
        query_params << "body=#{encoded_body}"
      end
    end

    uri.query = query_params.join('&') unless query_params.empty?

    log(uuid, 'DEBUG', 'Upstream URI built', path: path, query_params_count: query_params.length)

    http = Net::HTTP.new(uri.host, uri.port)

    # Choose request method based on environment variable
    request_class = if UPSTREAM_METHOD == 'POST'
                      Net::HTTP::Post
                    else
                      Net::HTTP::Get
                    end

    request = request_class.new(uri)

    # Copy headers
    r.env.each do |key, value|
      if key.start_with?('HTTP_')
        header_name = key[5..-1].split('_').map(&:capitalize).join('-')
        request[header_name] = value unless header_name == 'Host'
      end
    end

    # Handle request body based on upstream method
    if UPSTREAM_METHOD == 'POST' && body_content && !body_content.empty?
      # For POST requests, send the processed JSON as body
      request.body = body_content
      request['Content-Type'] = 'application/json'
      request['Content-Length'] = request.body.bytesize.to_s
    end

    log(uuid, 'INFO', 'Sending upstream request',
        method: UPSTREAM_METHOD,
        uri: uri.to_s,
        body_size: request.body&.bytesize || 0)

    begin
      start_time = Time.now
      response = http.request(request)
      elapsed = ((Time.now - start_time) * 1000).round(2)

      # Read and store the response body first
      response_body = response.body

      log(uuid, 'INFO', 'Response received',
          status: response.code,
          elapsed_ms: elapsed,
          body_size: response_body&.bytesize || 0)

      # Decompress if gzipped
      content_encoding = response['content-encoding']
      readable_body = decompress_if_gzipped(response_body, content_encoding, uuid)

      # Force encoding to UTF-8 if binary
      if readable_body && readable_body.encoding == Encoding::ASCII_8BIT
        readable_body = readable_body.force_encoding('UTF-8')
        log(uuid, 'DEBUG', 'Forced encoding to UTF-8')
      end

      # Parse JSON response to log root keys and allow manipulation if needed
      modified_response = false
      if readable_body && !readable_body.empty?
        begin
          parsed_response = JSON.parse(readable_body)
          if parsed_response.is_a?(Hash)
            root_keys = parsed_response.keys
            log(uuid, 'INFO', 'Response JSON root keys', keys: root_keys.join(', '))

            # Normalize hits.total.value for volto-globalsearch healthcheck compatibility
            normalize_hits_total(parsed_response['hits'], uuid)

            # Ensure elapsed key exists (preserve if already present)
            parsed_response['elapsed'] ||= []

            # Convert back to JSON for response
            readable_body = JSON.generate(parsed_response)
            modified_response = true
          else
            log(uuid, 'INFO', 'Response JSON type', type: parsed_response.class.name)
          end
        rescue JSON::ParserError => e
          log(uuid, 'WARN', 'Response is not valid JSON', error: e.message)
        end
      end

      # Re-compress if we modified the response and it was originally gzipped
      if modified_response && content_encoding&.include?('gzip')
        compressed = StringIO.new
        gz = Zlib::GzipWriter.new(compressed)
        gz.write(readable_body)
        gz.close
        response_body = compressed.string
        log(uuid, 'DEBUG', 'Re-compressed modified response',
            original_size: readable_body.bytesize,
            compressed_size: response_body.bytesize)
      elsif modified_response
        # Not gzipped, just use the modified body
        response_body = readable_body
      end

      if response.code.to_i >= 400
        log(uuid, 'ERROR', 'Error response from upstream',
            status: response.code,
            body_preview: readable_body&.slice(0, 500))
      end

      # Set response status
      self.response.status = response.code.to_i

      # Copy response headers
      response.each_header do |key, value|
        next if %w[content-length transfer-encoding connection].include?(key.downcase)

        self.response[key] = value
      end

      log(uuid, 'INFO', 'Request completed', final_status: self.response.status)

      # Return the stored response body
      # log(uuid, 'INFO', 'Response', response: response_body)

      response_body
    rescue StandardError => e
      log(uuid, 'ERROR', 'Exception during proxy request',
          error: e.message,
          backtrace: e.backtrace.first(5).join(' | '))
      self.response.status = 502
      self.response['Content-Type'] = 'application/json'
      JSON.generate({ error: 'Bad Gateway', message: e.message })
    end
  end

  route do |r|
    r.get 'health' do
      { status: 'healthy', proxy: 'active' }
    end

    # Catch all other requests and proxy them
    proxy_request(r)
  end
end
