require_relative "../test_helper"

class CatalogFiltersTest < ActionDispatch::IntegrationTest
  setup do
    @small = create_search_product(name: "Small", sizes: ["S"], color: "Белый", price: 2000)
    @large = create_search_product(name: "Large", sizes: ["L"], color: "Синий", price: 4000)
    create_search_product(name: "Wrong size", sizes: ["M"], color: "Белый", price: 3000)
    create_search_product(name: "Wrong color", sizes: ["S"], color: "Чёрный", price: 3000)
    create_search_product(name: "Too expensive", sizes: ["L"], color: "Синий", price: 4001)
    create_search_product(name: "Too cheap", sizes: ["S"], color: "Белый", price: 1999)
    create_search_product(name: "Draft", sizes: ["S"], color: "Белый", price: 3000, status: :draft)
  end

  test "sizes and colors match any selected value and price includes both boundaries" do
    get root_path, params: filters
    assert_response :success
    assert_select ".product-card h3", count: 2
    assert_select ".product-card h3", text: @small.name
    assert_select ".product-card h3", text: @large.name
    assert_select '.filter-form input[name="sizes[]"][checked]', count: 2
    assert_select '.filter-form input[name="colors[]"][checked]', count: 2
    assert_select '.filter-form select', count: 0
  end

  test "arrays persist through search sorting and product return" do
    get root_path, params: filters
    [".catalog-search", ".sort-form"].each do |form|
      assert_select "#{form} input[name='sizes[]']", count: 2
      assert_select "#{form} input[name='colors[]']", count: 2
    end
    document = Nokogiri::HTML(response.body)
    get document.at_css(".product-card-link")["href"]
    assert_response :success
    back = Nokogiri::HTML(response.body).at_css("[data-catalog-back]")["href"]
    assert_equal filters.stringify_keys, Rack::Utils.parse_nested_query(URI.parse(back).query)
  end

  test "removing one size retains the other filters and reset clears all filter groups" do
    get root_path, params: filters
    document = Nokogiri::HTML(response.body)
    get document.at_css('.filter-chip[aria-label="Убрать размер S"]')["href"]
    assert_select ".product-card h3", count: 1, text: @large.name
    reset = Nokogiri::HTML(response.body).at_css(".filter-actions a")["href"]
    assert_equal root_path, reset
  end

  test "price bounds normalize and malformed filters do not crash" do
    get root_path, params: filters.merge(min_price: "4000", max_price: "2000")
    assert_response :success
    assert_select ".product-card", count: 2
    get root_path, params: { sizes: { bad: "S" }, colors: { bad: "Белый" }, min_price: "oops", max_price: ["4000"] }
    assert_response :success
    assert_select ".product-card", count: 6
  end

  test "sort menu applies its selected order while retaining multiple filters" do
    get root_path, params: filters.merge(sort: "price_desc")
    assert_response :success
    assert_select '.sort-trigger span', text: "Сначала дороже"
    assert_select '.sort-option[aria-checked="true"][value="price_desc"]', count: 1
    assert_select '.sort-form[data-preserve-catalog-scroll="true"]', count: 1
    assert_select '.filter-form input[type="range"]', count: 0
    assert_select '[data-close-filters] svg', count: 1

    document = Nokogiri::HTML(response.body)
    assert_equal [@large.name, @small.name], document.css(".product-card h3").map(&:text)

    sort_form = document.at_css(".sort-form")
    query = sort_form.css('input[type="hidden"]').each_with_object({}) do |input, values|
      name = input["name"]
      if name.end_with?("[]")
        (values[name.delete_suffix("[]")] ||= []) << input["value"]
      else
        values[name] = input["value"]
      end
    end
    query["sort"] = sort_form.at_css('.sort-option[value="price_asc"]')["value"]
    get root_path, params: query
    assert_response :success
    assert_equal [@small.name, @large.name], Nokogiri::HTML(response.body).css(".product-card h3").map(&:text)
    assert_select '.filter-form input[name="sizes[]"][checked]', count: 2
    assert_select '.filter-form input[name="colors[]"][checked]', count: 2
  end

  private

  def filters
    { sizes: %w[S L], colors: %w[Белый Синий], min_price: "2000", max_price: "4000" }
  end
end
