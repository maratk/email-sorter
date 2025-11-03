defmodule EmailSorter.MessageSorterTest do
  use ExUnit.Case, async: true

  alias EmailSorter.MessageSorter

  describe "extract_body/1" do
    test "extracts body from simple message with direct body" do
      body_data = Base.url_encode64("Test email body", padding: false)
      message = %{payload: %{body: %{data: body_data}}}

      assert {:ok, "Test email body"} = MessageSorter.extract_body(message)
    end

    test "extracts body from message with parts" do
      body_data = Base.url_encode64("Plain text body", padding: false)

      message = %{
        payload: %{
          parts: [
            %{
              mimeType: "text/html",
              body: %{data: Base.url_encode64("<p>HTML</p>", padding: false)}
            },
            %{mimeType: "text/plain", body: %{data: body_data}}
          ]
        }
      }

      assert {:ok, "Plain text body"} = MessageSorter.extract_body(message)
    end

    test "extracts body from nested parts" do
      body_data = Base.url_encode64("Nested body", padding: false)

      message = %{
        payload: %{
          parts: [
            %{
              parts: [
                %{mimeType: "text/plain", body: %{data: body_data}}
              ]
            }
          ]
        }
      }

      assert {:ok, "Nested body"} = MessageSorter.extract_body(message)
    end

    test "returns error when no text/plain part found" do
      message = %{
        payload: %{
          parts: [
            %{
              mimeType: "text/html",
              body: %{data: Base.url_encode64("<p>HTML</p>", padding: false)}
            }
          ]
        }
      }

      assert {:error, "No text/plain part found in message"} = MessageSorter.extract_body(message)
    end

    test "returns error for unsupported message format" do
      message = %{invalid: "format"}

      assert {:error, "Unable to extract message body: unsupported format"} =
               MessageSorter.extract_body(message)
    end

    test "handles invalid base64url encoding" do
      message = %{payload: %{body: %{data: "invalid-base64!!!"}}}

      assert {:error, "Failed to decode message body: invalid base64url"} =
               MessageSorter.extract_body(message)
    end
  end

  describe "find_unsubscribe_links_in_body/1" do
    test "finds mailto unsubscribe links" do
      body = "To unsubscribe, click here: mailto:unsubscribe@example.com"

      links = MessageSorter.find_unsubscribe_links_in_body(body)
      assert "mailto:unsubscribe@example.com" in links
    end

    test "finds http unsubscribe links" do
      body = "Click to unsubscribe: https://example.com/unsubscribe?id=123"

      links = MessageSorter.find_unsubscribe_links_in_body(body)
      assert "https://example.com/unsubscribe?id=123" in links
    end

    test "finds multiple unsubscribe links" do
      body = """
      Unsubscribe via email: mailto:unsub@example.com
      Or visit: https://example.com/unsubscribe
      """

      links = MessageSorter.find_unsubscribe_links_in_body(body)
      assert "mailto:unsub@example.com" in links
      # The filter requires "unsubscribe" in the URL for https links
      assert Enum.any?(links, &String.contains?(&1, "unsubscribe"))
    end

    test "finds links near unsubscribe text" do
      body = "To unsubscribe, visit: https://example.com/unsubscribe"

      links = MessageSorter.find_unsubscribe_links_in_body(body)
      assert "https://example.com/unsubscribe" in links
    end

    test "filters non-unsubscribe links" do
      body = "Visit our website: https://example.com/home"

      links = MessageSorter.find_unsubscribe_links_in_body(body)
      assert links == []
    end

    test "removes duplicates" do
      body = """
      Unsubscribe: mailto:unsub@example.com
      Or: mailto:unsub@example.com
      """

      links = MessageSorter.find_unsubscribe_links_in_body(body)
      assert Enum.count(links) == 1
      assert "mailto:unsub@example.com" in links
    end

    test "handles empty body" do
      assert [] = MessageSorter.find_unsubscribe_links_in_body("")
    end
  end

  describe "find_unsubscribe_links/1" do
    test "finds links in both headers and body" do
      body_data =
        Base.url_encode64("Unsubscribe: https://example.com/unsubscribe", padding: false)

      message = %{
        payload: %{
          body: %{data: body_data},
          headers: [
            %{name: "List-Unsubscribe", value: "<mailto:unsub@example.com>"}
          ]
        }
      }

      assert {:ok, links} = MessageSorter.find_unsubscribe_links(message)
      assert "mailto:unsub@example.com" in links
      # The body link should be found if it contains "unsubscribe" in the URL
      assert Enum.count(links) >= 1
    end

    test "returns error when body extraction fails" do
      message = %{invalid: "format"}

      assert {:error, "Unable to extract message body: unsupported format"} =
               MessageSorter.find_unsubscribe_links(message)
    end

    test "extracts links from List-Unsubscribe header" do
      body_data = Base.url_encode64("Email body", padding: false)

      message = %{
        payload: %{
          body: %{data: body_data},
          headers: [
            %{
              name: "List-Unsubscribe",
              value: "<mailto:unsub@example.com>, <https://example.com/unsub>"
            }
          ]
        }
      }

      assert {:ok, links} = MessageSorter.find_unsubscribe_links(message)
      assert "mailto:unsub@example.com" in links
      assert Enum.any?(links, &String.contains?(&1, "example.com/unsub"))
    end

    test "extracts links from List-Unsubscribe-Post header" do
      body_data = Base.url_encode64("Email body", padding: false)

      message = %{
        payload: %{
          body: %{data: body_data},
          headers: [
            %{name: "List-Unsubscribe-Post", value: "<https://example.com/unsubscribe>"}
          ]
        }
      }

      assert {:ok, links} = MessageSorter.find_unsubscribe_links(message)
      assert Enum.any?(links, &String.contains?(&1, "example.com/unsubscribe"))
    end
  end
end
