require "test_helper"

module MaglevRedirects
  class RedirectCsvTest < ActiveSupport::TestCase
    def import(csv)
      file = Tempfile.new(%w[redirects .csv])
      file.write(csv)
      file.flush
      RedirectCsv.new(Rack::Test::UploadedFile.new(file.path, "text/csv")).import
    ensure
      file&.close!
    end

    test "exports every redirect" do
      rows = CSV.parse(RedirectCsv.export, headers: true)
      assert_equal RedirectCsv::EXPORT_HEADERS, rows.headers
      row = rows.find { |row| row["source"] == "/old-products" }
      assert_equal [ "/products", "301", "true", "3" ], row.values_at("target", "code", "active", "hits")
      assert_equal "false", rows.find { |row| row["source"] == "/retired" }["active"]
    end

    test "creates, updates and skips unchanged rows" do
      result = import(<<~CSV)
        source,target,code,active,notes
        /new-one,/products,302,,From the old site
        /OLD-PRODUCTS/,/products/utility,,,
        /blog/spring-sale,https://example.com/sale?ref=blog,302,yes,
      CSV

      assert result.success?, result.errors.inspect
      assert_equal [ 1, 1, 1 ], [ result.created, result.updated, result.unchanged ]
      assert_equal [ 302, "From the old site", true ], Redirect.find_by!(source_path: "/new-one").values_at(:status_code, :notes, :active)
      # An existing redirect keeps its own capitalization of the path
      assert_equal [ "/old-products", "/products/utility", 301 ],
                   maglev_redirects(:old_products).reload.values_at(:source_path, :target, :status_code)
    end

    test "imports an exported file unchanged" do
      result = import(RedirectCsv.export)
      assert result.success?, result.errors.inspect
      assert_equal [ 0, 0, Redirect.count ], [ result.created, result.updated, result.unchanged ]
    end

    test "reads loose headers, a BOM and WordPress Redirection's columns" do
      result = import("﻿Source URL,Target URL,Regex,Code,Title,Status\n/wp-page,/products,0,301,Old page,disabled\n")
      assert result.success?, result.errors.inspect
      redirect = Redirect.find_by!(source_path: "/wp-page")
      assert_equal [ "Old page", false ], redirect.values_at(:notes, :active)
    end

    test "imports nothing when any row is bad, listing the lines" do
      assert_no_difference "Redirect.count" do
        result = import(<<~CSV)
          from,to,code
          /fine,/products,301
          /maglev/editor,/products,301

          /bad-code,/products,307
        CSV

        assert_not result.success?
        assert_equal [ 3, 5 ], result.errors.map(&:first)
      end
      assert_nil Redirect.find_by(source_path: "/fine")
    end

    test "rejects regex rows and unknown active values" do
      result = import("source,target,regex,active\n/a,/b,1,\n/c,/d,,maybe\n")
      assert_equal 2, result.errors.size
    end

    test "requires source and target columns" do
      result = import("path,destination\n/a,/b\n")
      assert_match "source", result.errors.first.last
    end

    test "reports an unreadable file" do
      result = import("source,target\n\"/a,/b\n")
      assert_not result.success?
      assert_nil result.errors.first.first
    end

    test "needs a file" do
      assert_not RedirectCsv.new(nil).import.success?
    end
  end
end
