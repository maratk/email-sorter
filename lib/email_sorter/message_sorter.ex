defmodule EmailSorter.MessageSorter do
  @moduledoc """
  Processes Gmail messages by categorizing and summarizing them using OpenAI.
  """

  alias EmailSorter.OpenAISorter
  alias EmailSorter.Categories
  alias EmailSorter.Message

  @doc """
  Processes a Gmail message by extracting the body, categorizing and summarizing it.

  ## Parameters

    - `gmail_message` - A `GoogleApi.Gmail.V1.Model.Message` struct
    - `user_id` - The ID of the user who owns this message

  ## Returns

    - `{:ok, %EmailSorter.Message{}}` - On success, returns a Message struct with:
      - `body` - The extracted email body
      - `summary` - The AI-generated summary
      - `thread_id` - The Gmail thread ID
      - `message_id` - The Gmail message ID
      - `category_id` - The ID of the matching category
    - `{:error, reason}` - On failure (e.g., OpenAI API error, category not found)

  ## Examples

      {:ok, message} = MessageSorter.process(gmail_message, user_id)
  """
  def process(gmail_message, user_id) do
    with {:ok, body} <- extract_body(gmail_message),
         {:ok, category_name} <- get_category(body, user_id),
         {:ok, summary} <- get_summary(body),
         {:ok, category_id} <- get_category_id(category_name, user_id) do
      subject = extract_subject(gmail_message)
      html = extract_html(gmail_message)
      unsubscribe_links = extract_unsubscribe_links_safe(gmail_message)

      {:ok,
       %Message{
         body: body,
         subject: subject,
         html: html,
         summary: summary,
         thread_id: gmail_message.threadId,
         message_id: gmail_message.id,
         category_id: category_id,
         unsubscribe_links: unsubscribe_links
       }}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Extracts the plain text body from a Gmail message.

  ## Parameters

    - `gmail_message` - A `GoogleApi.Gmail.V1.Model.Message` struct or message part

  ## Returns

    - `{:ok, body}` - The extracted body text on success
    - `{:error, reason}` - On failure

  ## Examples

      {:ok, body} = MessageSorter.extract_body(gmail_message)
  """
  # Handle message with payload containing body directly
  def extract_body(%{payload: %{body: %{data: data}}}) when is_binary(data) do
    decode_base64url_body(data)
  end

  # Handle message with payload containing multiple parts
  def extract_body(%{payload: %{parts: parts}} = _message) when is_list(parts) do
    # Recursively search through parts to find text/plain
    case find_text_plain_part(parts) do
      nil -> {:error, "No text/plain part found in message"}
      part -> extract_body(part)
    end
  end

  # Handle individual message part with body
  def extract_body(%{body: %{data: data}} = _message) when is_binary(data) do
    decode_base64url_body(data)
  end

  # Handle individual message part with nested parts
  def extract_body(%{parts: parts} = _message) when is_list(parts) do
    case find_text_plain_part(parts) do
      nil -> {:error, "No text/plain part found in message"}
      part -> extract_body(part)
    end
  end

  def extract_body(_message) do
    {:error, "Unable to extract message body: unsupported format"}
  end

  defp decode_base64url_body(data) do
    try do
      {:ok, Base.url_decode64!(data, padding: false)}
    rescue
      ArgumentError ->
        {:error, "Failed to decode message body: invalid base64url"}
    end
  end

  defp find_text_plain_part(parts) do
    Enum.find(parts, fn
      %{mimeType: "text/plain"} ->
        true

      %{parts: nested_parts} when is_list(nested_parts) ->
        find_text_plain_part(nested_parts) != nil

      _ ->
        false
    end)
  end

  defp extract_subject(%{payload: %{headers: headers}}) when is_list(headers) do
    subject_header =
      Enum.find(headers, fn header ->
        String.downcase(get_header_name(header)) == "subject"
      end)

    case subject_header do
      %{value: value} when is_binary(value) -> value
      _ -> nil
    end
  end

  defp extract_subject(_), do: nil

  defp extract_html(gmail_message) do
    case find_html_part(gmail_message) do
      nil -> nil
      html_part -> decode_html_part(html_part)
    end
  end

  defp find_html_part(%{payload: %{parts: parts}}) when is_list(parts) do
    find_html_part_in_parts(parts)
  end

  defp find_html_part(%{parts: parts}) when is_list(parts) do
    find_html_part_in_parts(parts)
  end

  defp find_html_part(_), do: nil

  defp find_html_part_in_parts(parts) do
    Enum.find(parts, fn
      %{mimeType: "text/html"} ->
        true

      %{parts: nested_parts} when is_list(nested_parts) ->
        find_html_part_in_parts(nested_parts) != nil

      _ ->
        false
    end)
  end

  defp decode_html_part(%{body: %{data: data}}) when is_binary(data) do
    try do
      Base.url_decode64!(data, padding: false)
    rescue
      ArgumentError -> nil
    end
  end

  defp decode_html_part(_), do: nil

  defp extract_unsubscribe_links_safe(gmail_message) do
    case find_unsubscribe_links(gmail_message) do
      {:ok, links} -> links
      _ -> []
    end
  end

  defp get_category(body, user_id) do
    categories = EmailSorter.Categories.list_categories(user_id)

    case OpenAISorter.categorize_email(body, categories) do
      {:error, reason} -> {:error, "Failed to categorize: #{reason}"}
      category_name -> {:ok, category_name}
    end
  end

  defp get_summary(body) do
    case OpenAISorter.summarize_email(body) do
      {:error, reason} -> {:error, "Failed to summarize: #{reason}"}
      summary -> {:ok, summary}
    end
  end

  defp get_category_id(category_name, user_id) do
    case Categories.get_category_by_name(category_name, user_id) do
      nil ->
        {:error, "Category '#{category_name}' not found in database"}

      category ->
        {:ok, category.id}
    end
  end

  @doc """
  Searches for unsubscribe links in a Gmail message.

  This function checks both email headers (List-Unsubscribe) and the message body
  for unsubscribe links. It supports various formats including:
  - mailto: links
  - http:// and https:// URLs
  - List-Unsubscribe headers

  ## Parameters

    - `gmail_message` - A `GoogleApi.Gmail.V1.Model.Message` struct

  ## Returns

    - `{:ok, links}` - A list of unsubscribe links found (strings)
    - `{:error, reason}` - On failure

  ## Examples

      {:ok, links} = MessageSorter.find_unsubscribe_links(gmail_message)
      # {:ok, ["mailto:unsubscribe@example.com", "https://example.com/unsubscribe"]}
  """
  def find_unsubscribe_links(gmail_message) do
    with {:ok, body} <- extract_body(gmail_message) do
      header_links = extract_unsubscribe_headers(gmail_message)
      body_links = extract_unsubscribe_from_body(body)
      all_links = (header_links ++ body_links) |> Enum.uniq()
      {:ok, all_links}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Searches for unsubscribe links in message body text.

  ## Parameters

    - `body` - The email body text as a string

  ## Returns

    - A list of unsubscribe links found (strings)

  ## Examples

      links = MessageSorter.find_unsubscribe_links_in_body("Click here to unsubscribe: https://example.com/unsubscribe")
      # ["https://example.com/unsubscribe"]
  """
  def find_unsubscribe_links_in_body(body) when is_binary(body) do
    extract_unsubscribe_from_body(body)
  end

  defp extract_unsubscribe_headers(%{payload: %{headers: headers}}) when is_list(headers) do
    headers
    |> Enum.filter(fn header ->
      name = String.downcase(get_header_name(header))
      name in ["list-unsubscribe", "list-unsubscribe-post"]
    end)
    |> Enum.flat_map(&parse_list_unsubscribe_header/1)
    |> Enum.filter(&(&1 != nil))
  end

  defp extract_unsubscribe_headers(_), do: []

  defp get_header_name(%{name: name}) when is_binary(name), do: name
  defp get_header_name(_), do: ""

  defp parse_list_unsubscribe_header(%{value: value}) when is_binary(value) do
    # List-Unsubscribe header can contain multiple links separated by commas
    # Format can be: <mailto:...>, <https://...>, or plain URLs
    value
    |> String.split(",")
    |> Enum.flat_map(fn part ->
      part
      |> String.trim()
      |> extract_links_from_unsubscribe_header()
    end)
  end

  defp parse_list_unsubscribe_header(_), do: []

  defp extract_links_from_unsubscribe_header(header_value) do
    # Match <mailto:...> or <https://...> or <http://...>
    regex = ~r/<(mailto:[^>]+|https?:\/\/[^>]+)>/

    regex
    |> Regex.scan(header_value)
    |> Enum.map(fn [_, link] -> link end)
    |> case do
      [] ->
        # If no angle brackets, try to extract plain URLs or mailto links
        extract_plain_unsubscribe_links(header_value)

      links ->
        links
    end
  end

  defp extract_plain_unsubscribe_links(text) do
    # Match mailto: or http(s):// links that might be in the header value
    regex = ~r/(mailto:[^\s<>]+|https?:\/\/[^\s<>]+)/i
    regex |> Regex.scan(text) |> Enum.map(fn [link] -> link end)
  end

  defp extract_unsubscribe_from_body(body) when is_binary(body) do
    # Case-insensitive search for unsubscribe links in body
    # Pattern matches: unsubscribe followed by common separators and then URLs
    patterns = [
      # mailto: links
      ~r/mailto:\s*[^\s<>"']+/i,
      # http(s):// links that contain "unsubscribe" in the path or near the link
      ~r/https?:\/\/[^\s<>"']*unsubscribe[^\s<>"']*/i,
      # Links near "unsubscribe" text (captures link after "unsubscribe" text)
      ~r/unsubscribe[^\w]*[:\s]+(https?:\/\/[^\s<>"']+|mailto:[^\s<>"']+)/i,
      # Links before "unsubscribe" text
      ~r/(https?:\/\/[^\s<>"']+|mailto:[^\s<>"']+)[^\w]*unsubscribe/i
    ]

    patterns
    |> Enum.flat_map(&Regex.scan(&1, body))
    |> Enum.map(fn
      [full_match] -> full_match
      [_full, captured_link] -> captured_link
    end)
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&(&1 != ""))
    |> Enum.uniq()
    |> filter_unsubscribe_links()
  end

  defp extract_unsubscribe_from_body(_), do: []

  defp filter_unsubscribe_links(links) do
    # Filter to only include links that appear to be unsubscribe-related
    # Exclude common non-unsubscribe URLs that might match accidentally
    Enum.filter(links, fn link ->
      link_lower = String.downcase(link)
      unsubscribe_indicators = ["unsubscribe", "opt-out", "optout", "remove"]
      has_indicator = Enum.any?(unsubscribe_indicators, &String.contains?(link_lower, &1))

      # Include mailto links (likely unsubscribe)
      is_mailto = String.starts_with?(String.downcase(link), "mailto:")
      # Include http(s) links that contain unsubscribe indicators
      is_http_unsubscribe =
        Regex.match?(~r/^https?:\/\/.*(unsubscribe|opt[-_]?out|remove)/i, link)

      has_indicator or is_mailto or is_http_unsubscribe
    end)
  end
end
